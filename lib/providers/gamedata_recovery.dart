import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/models/errors.dart';
import 'package:sagahelper/models/server_state.dart';
import 'package:sagahelper/providers/cache_provider.dart';
import 'package:sagahelper/providers/connectivity_provider.dart';
import 'package:sagahelper/providers/entity_catalog_provider.dart';
import 'package:sagahelper/providers/item_table_provider.dart';
import 'package:sagahelper/providers/operator_list_provider.dart';
import 'package:sagahelper/providers/server_provider.dart';

/// Vista cuyo flujo de datos depende del gamedata.
enum GamedataFlow { operators, items, entities }

/// Servidores para los que ya se ha pedido la descarga de recuperación en esta
/// ejecución.
///
/// Sin este freno, cada rebuild de la pantalla con el error volvía a lanzar
/// `downloadLastest` (que borra la carpeta y re-descarga): un bucle infinito.
final Set<String> _requestedServers = <String>{};

/// Permite que la pantalla de error vuelva a pedir la descarga de recuperación
/// para [server] tras un reintento manual.
void forgetGamedataRecoveryRequest(Server server) {
  _requestedServers.remove(server.folderLabel);
}

/// ¿El estado del servidor o el error exigen relanzar la descarga completa?
///
/// Un fallo de un extra (item/handbook) se recupera invalidando su provider;
/// solo los estados `error`/`hasUpdate` o el gamedata ausente necesitan borrar
/// y re-descargar.
bool shouldDownloadGamedata(DataState state, Object? error) {
  return state == DataState.error ||
      state == DataState.hasUpdate ||
      isMissingGamedataError(error);
}

/// Pide UNA descarga del gamedata cuando el fallo fue por datos ausentes.
///
/// El check de arranque (`GamedataBootstrap`) puede fallar (por ejemplo, si la
/// sonda de conexión no ha resuelto todavía): se reintenta una vez por
/// servidor. Si vuelve a fallar, la pantalla muestra el error con su botón de
/// reintento manual.
void requestGamedataIfMissing(WidgetRef ref, Object? error) {
  if (!isMissingGamedataError(error)) return;

  final Server server = ref.read(currentServerStateProvider).server;
  if (_requestedServers.contains(server.folderLabel)) return;
  if (ref.read(currentServerStateProvider).state == DataState.downloading) return;

  _requestedServers.add(server.folderLabel);

  // La sonda de conexión resuelve en unos ms: sin esperarla, la descarga se
  // cancela por "sin conexión" cuando en realidad sí hay red.
  final Future<List<ConnectivityResult>> probe = ref.read(connectivityProvider.future);

  // La descarga se lanza en el siguiente frame: `downloadLastest` puede tocar
  // el estado del servidor de forma síncrona y no se puede modificar un
  // provider mientras se construye el árbol.
  final ServerNotifier notifier = ref.read(currentServerNotifierProvider);
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    try {
      await probe;
    } catch (_) {
      // Sin sonda se intenta igualmente.
    }
    notifier.downloadLastest();
  });
}

/// Reintento manual de una vista: olvida el guard, invalida su flujo y, si
/// hace falta, relanza la descarga completa. El `Future` termina cuando la
/// descarga (si la hubo) y el provider del flujo han terminado, para que la
/// página pueda mantener el saga visible hasta el resultado final.
Future<void> retryGamedata(
  WidgetRef ref, {
  required GamedataFlow flow,
  Object? error,
}) async {
  final ServerState serverState = ref.read(currentServerStateProvider);
  forgetGamedataRecoveryRequest(serverState.server);
  if (shouldDownloadGamedata(serverState.state, error)) {
    await ref.read(currentServerNotifierProvider).downloadLastest();
  }
  _invalidateFlow(ref, flow);
  await _awaitFlow(ref, flow);
}

Future<void> _awaitFlow(WidgetRef ref, GamedataFlow flow) async {
  try {
    switch (flow) {
      case GamedataFlow.operators:
        await ref.read(operatorListProvider.future);
      case GamedataFlow.items:
        await ref.read(itemTableProvider.future);
      case GamedataFlow.entities:
        await ref.read(entityCatalogProvider.future);
    }
  } catch (_) {
    // El provider conserva el error y la página lo pinta al bajar `retrying`.
  }
}

/// Vuelve a pedir los datos cuando la descarga del gamedata termina (bien o
/// mal): si terminó bien, la vista se recalcula con los archivos nuevos; si
/// falló, al menos comprueba lo que haya quedado en disco.
void invalidateWhenGamedataSettles(
  WidgetRef ref, {
  Set<GamedataFlow> flows = const <GamedataFlow>{GamedataFlow.operators},
}) {
  ref.listen(currentServerStateProvider, (ServerState? previous, ServerState next) {
    final bool wasDownloading = previous?.state == DataState.downloading;
    final bool settled =
        next.state == DataState.upToDate || next.state == DataState.error;
    if (!wasDownloading || !settled) return;
    for (final GamedataFlow flow in flows) {
      _invalidateFlow(ref, flow);
    }
  });
}

void _invalidateFlow(WidgetRef ref, GamedataFlow flow) {
  switch (flow) {
    case GamedataFlow.operators:
      ref.invalidate(operatorListProvider);
      ref.invalidate(cacheProvider);
    case GamedataFlow.items:
      ref.invalidate(itemTableDownloadProvider);
      ref.invalidate(itemTableProvider);
    case GamedataFlow.entities:
      ref.invalidate(enemyHandbookDownloadProvider);
      ref.invalidate(enemyHandbookProvider);
      ref.invalidate(operatorListProvider);
      ref.invalidate(cacheProvider);
      ref.invalidate(entityCatalogProvider);
  }
}

/// Feedback inmediato para el Retry de una página: mantiene `retrying` en
/// `true` mientras `retryGamedata` espera la descarga y el provider.
mixin GamedataRetryState<T extends StatefulWidget> on State<T> {
  bool retryingGamedata = false;

  Future<void> retryGamedataFromPage(
    WidgetRef ref, {
    required GamedataFlow flow,
    Object? error,
  }) async {
    if (retryingGamedata) return;
    setState(() => retryingGamedata = true);
    try {
      await retryGamedata(ref, flow: flow, error: error);
    } finally {
      if (mounted) setState(() => retryingGamedata = false);
    }
  }
}
