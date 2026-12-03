import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/models/news/operator_news_record.dart';
import 'package:sagahelper/models/news/operator_news_store.dart';
import 'package:sagahelper/providers/config_provider.dart';
import 'package:sagahelper/providers/server_provider.dart' show Server;

final operatorNewsStoreProvider = Provider<OperatorNewsStore>((ref) {
  throw UnimplementedError('Override with ProviderScope');
});

/// Registro de operadores conocidos, indexado por `Server.folderLabel`.
final operatorNewsProvider =
    NotifierProvider<OperatorNewsNotifier, Map<String, OperatorNewsRecord>>(
  OperatorNewsNotifier.new,
);

/// Ids de los operadores que se marcan como nuevos en el servidor actual.
final newOperatorIdsProvider = Provider<Set<String>>((ref) {
  final Server server = ref.watch(configProvider.select((p) => p.currentServer));
  final Map<String, OperatorNewsRecord> records = ref.watch(operatorNewsProvider);
  return records[server.folderLabel]?.newIds ?? const <String>{};
});

class OperatorNewsNotifier extends Notifier<Map<String, OperatorNewsRecord>> {
  @override
  Map<String, OperatorNewsRecord> build() {
    final OperatorNewsStore store = ref.read(operatorNewsStoreProvider);
    final Map<String, OperatorNewsRecord> records = {};
    for (final Server server in Server.values) {
      final OperatorNewsRecord? record = store.read(server.folderLabel);
      if (record != null) records[server.folderLabel] = record;
    }
    return records;
  }

  /// Actualiza el registro del servidor con los ids de operadores actuales.
  ///
  /// Sin versión conocida no hay nada que comparar: no se toca el registro.
  Future<void> reconcile({
    required Server server,
    required String? version,
    required Set<String> operatorIds,
  }) async {
    if (version == null || version.isEmpty) return;
    final String key = server.folderLabel;
    final OperatorNewsRecord? previous = state[key];
    final OperatorNewsRecord? updated = reconcileOperatorNews(
      previous: previous,
      version: version,
      currentIds: operatorIds,
    );
    if (updated == null || identical(updated, previous)) return;
    state = {...state, key: updated};
    await ref.read(operatorNewsStoreProvider).write(key, updated);
  }

  /// Olvida el registro del servidor. Se llama desde la acción de borrado de
  /// datos del usuario, nunca desde la descarga (que borra los archivos para
  /// re-descargarlos pero debe conservar el historial para detectar los nuevos).
  Future<void> forget(Server server) async {
    final String key = server.folderLabel;
    if (!state.containsKey(key)) return;
    state = {...state}..remove(key);
    try {
      await ref.read(operatorNewsStoreProvider).remove(key);
    } catch (error) {
      // El borrado de datos del servidor no puede fallar por el historial.
      debugPrint('operator news forget failed: $error');
    }
  }
}
