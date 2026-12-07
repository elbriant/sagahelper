import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/core/account/account_api.dart';
import 'package:sagahelper/core/account/account_parser.dart';
import 'package:sagahelper/core/net.dart';
import 'package:sagahelper/models/account/account_inventory.dart';
import 'package:sagahelper/models/account/account_operator.dart';
import 'package:sagahelper/models/account/account_server.dart';
import 'package:sagahelper/models/account/account_session.dart';
import 'package:sagahelper/models/account/account_snapshot.dart';
import 'package:sagahelper/models/account/account_store.dart';
import 'package:sagahelper/models/config/config_manager.dart' show ConfigKeys;
import 'package:sagahelper/models/server_state.dart' show DataState;
import 'package:sagahelper/providers/cache_provider.dart';
import 'package:sagahelper/providers/config_provider.dart';
import 'package:sagahelper/providers/server_provider.dart';

const Object _accountUnset = Object();
const Duration kAccountRefreshMaxAge = Duration(minutes: 2);

enum AccountPhase { idle, sendingCode, loggingIn, loadingData, ready, error }

@immutable
class AccountState {
  const AccountState({
    this.session,
    this.snapshot,
    this.phase = AccountPhase.idle,
    this.errorMessage,
    this.lastFetch,
  });

  final AccountSession? session;
  final AccountSnapshot? snapshot;
  final AccountPhase phase;
  final String? errorMessage;
  final DateTime? lastFetch;

  AccountState copyWith({
    Object? session = _accountUnset,
    Object? snapshot = _accountUnset,
    AccountPhase? phase,
    Object? errorMessage = _accountUnset,
    Object? lastFetch = _accountUnset,
  }) {
    return AccountState(
      session: identical(session, _accountUnset)
          ? this.session
          : session as AccountSession?,
      snapshot: identical(snapshot, _accountUnset)
          ? this.snapshot
          : snapshot as AccountSnapshot?,
      phase: phase ?? this.phase,
      errorMessage: identical(errorMessage, _accountUnset)
          ? this.errorMessage
          : errorMessage as String?,
      lastFetch: identical(lastFetch, _accountUnset)
          ? this.lastFetch
          : lastFetch as DateTime?,
    );
  }
}

final accountStoreProvider = Provider<AccountStore>((ref) {
  throw UnimplementedError('Override with ProviderScope');
});

final accountBaseUrlProvider = Provider<String>((ref) {
  return ref.watch(
    configProvider.select((settings) => settings.accountBaseUrl),
  );
});

final accountApiProvider = Provider<AccountApi>((ref) {
  final AccountApi api = AccountApi(
    baseUrl: ref.watch(accountBaseUrlProvider),
  );
  ref.onDispose(api.close);
  return api;
});

final accountProvider = NotifierProvider<AccountController, AccountState>(
  AccountController.new,
);

class AccountController extends Notifier<AccountState> {
  Future<void>? _inFlight;
  int _inFlightGeneration = -1;
  int _generation = 0;
  bool _disposed = false;
  bool _syncedThisSession = false;

  @override
  AccountState build() {
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
      _generation++;
    });
    final AccountStore store = ref.read(accountStoreProvider);
    final AccountSession? session = store.readSession();
    final AccountSnapshot? cached =
        session == null ? null : store.readSnapshot();
    return AccountState(
      session: session,
      snapshot: cached,
      phase: cached == null ? AccountPhase.idle : AccountPhase.ready,
      lastFetch: cached?.fetchedAt,
    );
  }

  Future<void> sendCode(String email, AccountServer server) async {
    if (_disposed) return;
    final String? validation = _validateEmail(email);
    if (validation != null) {
      state = state.copyWith(
        phase: AccountPhase.error,
        errorMessage: validation,
      );
      return;
    }

    final int generation = _generation;
    state = state.copyWith(
      phase: AccountPhase.sendingCode,
      errorMessage: null,
    );
    try {
      await ref.read(accountApiProvider).sendCode(
            server: server,
            email: email.trim(),
          );
      if (!_isCurrent(generation)) return;
      state = state.copyWith(
        phase: AccountPhase.idle,
        errorMessage: null,
      );
    } catch (error) {
      if (!_isCurrent(generation)) return;
      state = state.copyWith(
        phase: AccountPhase.error,
        errorMessage: _accountErrorMessage(error),
      );
    }
  }

  Future<void> login(String email, String code, AccountServer server) async {
    if (_disposed) return;
    final String? validation = _validateEmail(email);
    if (validation != null) {
      state = state.copyWith(
        phase: AccountPhase.error,
        errorMessage: validation,
      );
      return;
    }
    final String trimmedCode = code.trim();
    if (trimmedCode.isEmpty) {
      state = state.copyWith(
        phase: AccountPhase.error,
        errorMessage: 'Enter the code from your email.',
      );
      return;
    }

    final int generation = _generation;
    state = state.copyWith(
      phase: AccountPhase.loggingIn,
      errorMessage: null,
    );
    try {
      final AccountSession session = await ref.read(accountApiProvider).login(
            server: server,
            email: email.trim(),
            code: trimmedCode,
          );
      if (!_isCurrent(generation)) return;
      _generation++;
      final int loginGeneration = _generation;

      AccountStore? store;
      try {
        final AccountStore accountStore = ref.read(accountStoreProvider);
        store = accountStore;
        await accountStore.clearSnapshot();
        await accountStore.writeSession(session);
      } catch (_) {
        // La sesión ya es válida en memoria; un fallo de Hive no cancela el
        // login.
      }
      if (!_isCurrent(loginGeneration)) {
        // Un logout durante la escritura no puede dejar la sesión en disco.
        try {
          await store?.clearSession();
        } catch (_) {
          // Best-effort: el estado en memoria ya está cerrado.
        }
        return;
      }

      state = AccountState(session: session);
      _syncedThisSession = true;
      if (_isMismatch(session)) return;
      await loadData(force: true);
    } catch (error) {
      if (!_isCurrent(generation)) return;
      state = state.copyWith(
        phase: AccountPhase.error,
        errorMessage: _accountErrorMessage(error),
      );
    }
  }

  Future<void> loadData({bool force = false}) {
    final AccountSession? session = state.session;
    if (session == null || _disposed || _isMismatch(session)) {
      return Future<void>.value();
    }

    final Future<void>? running = _inFlight;
    if (running != null && _inFlightGeneration == _generation) {
      return running;
    }

    final DateTime? lastFetch = state.lastFetch;
    if (!force &&
        state.snapshot != null &&
        lastFetch != null &&
        DateTime.now().toUtc().difference(lastFetch) < kAccountRefreshMaxAge) {
      return Future<void>.value();
    }

    final int generation = _generation;
    state = state.copyWith(
      phase: AccountPhase.loadingData,
      errorMessage: null,
    );
    final Future<void> operation = _loadData(session, generation);
    final Future<void> tracked = _trackLoad(operation, generation);
    _inFlight = tracked;
    _inFlightGeneration = generation;
    return tracked;
  }

  /// Sincroniza una sola vez por arranque de la app; el sidebar puede abrirse
  /// muchas veces sin volver a pedir la cuenta.
  Future<void> syncOnce() async {
    if (_syncedThisSession || _disposed) return;
    final AccountSession? session = state.session;
    if (session == null || _isMismatch(session)) return;
    _syncedThisSession = true;
    await loadData(force: true);
  }

  Future<void> logout() async {
    if (_disposed) return;
    _generation++;
    _inFlight = null;
    _inFlightGeneration = -1;
    _syncedThisSession = false;
    state = const AccountState();
    try {
      final AccountStore store = ref.read(accountStoreProvider);
      await store.clearSnapshot();
      await store.clearSession();
    } catch (_) {
      // El estado en memoria ya quedó limpio; el borrado es best-effort.
    }
  }

  Future<void> switchToAccountServer() async {
    final AccountSession? session = state.session;
    if (session == null || _disposed) return;

    final Server target = session.server.toServer();
    if (ref.read(configProvider).currentServer != target) {
      try {
        await ref.read(configProvider.notifier).updateSettings(
              ConfigKeys.currentServer,
              target,
            );
      } catch (_) {
        if (_disposed) return;
        state = state.copyWith(
          phase: AccountPhase.error,
          errorMessage: 'Could not switch the app server. Try again.',
        );
        return;
      }
      if (_disposed) return;
      ref.invalidate(cacheProvider);
    }

    await loadData(force: true);
    unawaited(_ensureServerGamedata(target));
  }

  Future<void> retry() async {
    final AccountSession? session = state.session;
    if (session == null || _disposed || _isMismatch(session)) return;
    await loadData(force: true);
  }

  Future<void> _ensureServerGamedata(Server server) async {
    try {
      final ServerNotifier notifier = ref.read(serverProvider(server).notifier);
      if (!await notifier.existFiles()) {
        await notifier.downloadLastest();
      }
    } catch (_) {
      // El estado del servidor ya muestra el error; no bloquea la cuenta.
    }
  }

  Future<void> _loadData(AccountSession session, int generation) async {
    try {
      final String favorRaw = await _favorTableRaw();
      if (!_isCurrent(generation)) return;

      final String raw =
          await ref.read(accountApiProvider).fetchRawUserJson(session);
      if (!_isCurrent(generation)) return;

      final AccountSnapshot snapshot = await compute(
        parseAccountSnapshot,
        <String>[raw, favorRaw],
      );
      if (!_isCurrent(generation)) return;

      state = state.copyWith(
        snapshot: snapshot,
        phase: AccountPhase.ready,
        errorMessage: null,
        lastFetch: snapshot.fetchedAt ?? DateTime.now().toUtc(),
      );
      _syncedThisSession = true;
      try {
        await ref.read(accountStoreProvider).writeSnapshot(snapshot);
      } catch (_) {
        // La caché local es una mejora; el snapshot en memoria ya está listo.
      }
    } on AccountAuthException catch (error) {
      if (!_isCurrent(generation)) return;
      if (error.sessionExpired) {
        try {
          final AccountStore store = ref.read(accountStoreProvider);
          await store.clearSnapshot();
          await store.clearSession();
        } catch (_) {
          // La sesión en memoria también se limpia abajo.
        }
        if (!_isCurrent(generation)) return;
        state = const AccountState(
          phase: AccountPhase.error,
          errorMessage: kAccountSessionExpiredMessage,
        );
        return;
      }
      if (_isCurrent(generation)) {
        final String message = error.message;
        state = state.snapshot != null
            ? state.copyWith(
                phase: AccountPhase.ready,
                errorMessage: message,
              )
            : state.copyWith(
                phase: AccountPhase.error,
                errorMessage: message,
              );
      }
    } catch (error) {
      if (!_isCurrent(generation)) return;
      final String message = _accountErrorMessage(error);
      state = state.snapshot != null
          ? state.copyWith(phase: AccountPhase.ready, errorMessage: message)
          : state.copyWith(phase: AccountPhase.error, errorMessage: message);
    }
  }

  Future<String> _favorTableRaw() async {
    try {
      final ServerNotifier notifier = ref.read(currentServerNotifierProvider);
      final String? cached =
          await notifier.tryGetFile(GameFile.favorTable.path);
      if (cached != null) return cached;
      // No bloquear el perfil esperando una descarga completa del gamedata.
      if (ref.read(currentServerStateProvider).state == DataState.downloading) {
        return '';
      }
      final bool ready = await notifier.ensureExtraFiles(
        files: <String>[GameFile.favorTable.path],
      );
      if (!ready) return '';
      return await notifier.getFile(GameFile.favorTable.path);
    } catch (_) {
      // Sin favor_table el perfil sigue siendo útil; solo falta el trust.
      return '';
    }
  }

  Future<void> _trackLoad(Future<void> operation, int generation) async {
    try {
      await operation;
    } finally {
      if (_inFlightGeneration == generation && _generation == generation) {
        _inFlight = null;
        _inFlightGeneration = -1;
      }
    }
  }

  bool _isCurrent(int generation) => !_disposed && _generation == generation;

  bool _isMismatch(AccountSession session) {
    return session.server.toServer() != ref.read(configProvider).currentServer;
  }

  String _accountErrorMessage(Object error) {
    if (error is AccountException) return error.message;
    if (error is NetException) {
      return switch (error.kind) {
        NetErrorKind.timeout => 'The account server took too long to respond.',
        NetErrorKind.network => 'Could not connect to the account server.',
        NetErrorKind.http =>
          'The account server returned an error. Try again later.',
      };
    }
    return 'Something went wrong while contacting the account server.';
  }

  String? _validateEmail(String email) {
    final String trimmed = email.trim();
    if (trimmed.isEmpty) return 'Enter your email address.';
    final int at = trimmed.indexOf('@');
    if (at <= 0 ||
        at == trimmed.length - 1 ||
        !trimmed.substring(at + 1).contains('.')) {
      return 'Enter a valid email address.';
    }
    return null;
  }
}

final accountMismatchProvider = Provider<bool>((ref) {
  final AccountSession? session = ref.watch(
    accountProvider.select((AccountState state) => state.session),
  );
  final Server currentServer = ref.watch(
    configProvider.select((settings) => settings.currentServer),
  );
  return session != null && session.server.toServer() != currentServer;
});

final accountSnapshotProvider = Provider<AccountSnapshot?>((ref) {
  return ref.watch(
    accountProvider.select((AccountState state) => state.snapshot),
  );
});

final accountOperatorsProvider =
    Provider<Map<String, AccountOperatorProgress>>((ref) {
  return ref.watch(accountSnapshotProvider)?.operators ??
      const <String, AccountOperatorProgress>{};
});

final accountInventoryProvider = Provider<AccountInventory?>((ref) {
  return ref.watch(accountSnapshotProvider)?.inventory;
});

final accountOwnedSkinsProvider = Provider<Set<String>>((ref) {
  return ref.watch(accountSnapshotProvider)?.ownedSkins ?? const <String>{};
});

final accountOperatorProgressProvider =
    Provider<AccountOperatorProgress?>((ref) => null);

/// `true` solo dentro de `/account/operators/:id`: distingue "no owned" de la
/// ficha normal, donde no hay progreso de cuenta.
final accountModeProvider = Provider<bool>((ref) => false);
