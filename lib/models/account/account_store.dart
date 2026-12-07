import 'dart:async';

import 'package:hive_ce/hive.dart';
import 'package:sagahelper/core/account/account_snapshot_codec.dart';
import 'package:sagahelper/models/account/account_session.dart';
import 'package:sagahelper/models/account/account_snapshot.dart';

class AccountStore {
  static const String boxName = 'account';
  static const String sessionKey = 'session';
  static const String snapshotKey = 'snapshot';
  static const Duration snapshotMaxAge = Duration(days: 7);

  Box<dynamic>? _box;
  AccountSession? _memorySession;
  AccountSnapshot? _memorySnapshot;

  bool get isAvailable => _box != null;

  Future<void> init() async {
    try {
      _box = await Hive.openBox<dynamic>(boxName);
    } catch (_) {
      _box = null;
    }
  }

  AccountSession? readSession() {
    final Box<dynamic>? box = _box;
    if (box == null) return _memorySession;
    try {
      final AccountSession? stored =
          AccountSession.fromJson(box.get(sessionKey));
      return _memorySession ?? stored;
    } catch (_) {
      return _memorySession;
    }
  }

  Future<void> writeSession(AccountSession session) async {
    if (!session.isValid) {
      throw ArgumentError.value(session, 'session', 'must be valid');
    }
    _memorySession = session;
    final Box<dynamic>? box = _box;
    if (box == null) return;
    try {
      await box.put(sessionKey, session.toJson());
    } catch (_) {
      // Hive puede fallar después de abrirse (cuota de IndexedDB, disco
      // lleno): la sesión sigue viva en memoria durante esta ejecución.
    }
  }

  Future<void> clearSession() async {
    _memorySession = null;
    final Box<dynamic>? box = _box;
    if (box == null) return;
    try {
      await box.delete(sessionKey);
    } catch (_) {
      // Borrar es best-effort: el estado en memoria ya se limpió.
    }
  }

  AccountSnapshot? readSnapshot() {
    final AccountSnapshot? memory = _memorySnapshot;
    if (memory != null) return _fresh(memory) ? memory : null;

    final Box<dynamic>? box = _box;
    if (box == null) return null;
    try {
      final AccountSnapshot? stored =
          accountSnapshotFromJson(box.get(snapshotKey));
      if (stored == null || !_fresh(stored)) {
        unawaited(box.delete(snapshotKey));
        return null;
      }
      _memorySnapshot = stored;
      return stored;
    } catch (_) {
      return null;
    }
  }

  Future<void> writeSnapshot(AccountSnapshot snapshot) async {
    _memorySnapshot = snapshot;
    final Box<dynamic>? box = _box;
    if (box == null) return;
    try {
      await box.put(snapshotKey, accountSnapshotToJson(snapshot));
    } catch (_) {
      // Best-effort: la copia en memoria sigue disponible.
    }
  }

  Future<void> clearSnapshot() async {
    _memorySnapshot = null;
    final Box<dynamic>? box = _box;
    if (box == null) return;
    try {
      await box.delete(snapshotKey);
    } catch (_) {
      // Best-effort.
    }
  }

  bool _fresh(AccountSnapshot snapshot) {
    final DateTime? fetchedAt = snapshot.fetchedAt;
    if (fetchedAt == null) return false;
    return DateTime.now().toUtc().difference(fetchedAt) < snapshotMaxAge;
  }
}
