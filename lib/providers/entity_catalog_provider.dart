import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/core/entities/catalog_builder.dart';
import 'package:sagahelper/models/entities/catalog_entry.dart';
import 'package:sagahelper/models/entities/enemy_handbook.dart';
import 'package:sagahelper/providers/cache_provider.dart';
import 'package:sagahelper/providers/config_provider.dart';
import 'package:sagahelper/providers/operator_list_provider.dart';
import 'package:sagahelper/providers/provider_retry.dart';
import 'package:sagahelper/providers/server_provider.dart';

/// Parsea el handbook de enemigos: `enemyData` + `levelInfoList`.
///
/// Debe ser top-level para poder mandarla a `compute`.
EnemyHandbook parseEnemyHandbook(String raw) {
  final Object? decoded = jsonDecode(raw);
  if (decoded is! Map) {
    return const EnemyHandbook(enemyData: <String, dynamic>{}, levelInfoList: <dynamic>[]);
  }

  final Object? enemyData = decoded['enemyData'];
  final Object? levelInfoList = decoded['levelInfoList'];

  return EnemyHandbook(
    enemyData: enemyData is Map ? enemyData.cast<String, dynamic>() : const <String, dynamic>{},
    levelInfoList: levelInfoList is List ? levelInfoList : const <dynamic>[],
  );
}

/// Descarga (si hace falta) el handbook de enemigos del servidor.
///
/// Es la fase de red: mientras está en curso la pantalla avisa con el saga.
/// El montaje del catálogo ya es local.
final enemyHandbookDownloadProvider = FutureProvider<bool>((ref) async {
  final Server server = ref.watch(configProvider.select((p) => p.currentServer));
  final ServerNotifier notifier = ref.read(serverProvider(server).notifier);
  return notifier.ensureExtraFiles(files: [GameFile.enemyHandbook.path]);
},
  retry: dataProviderRetry,
);

/// Handbook de enemigos del servidor actual.
final enemyHandbookProvider = FutureProvider<EnemyHandbook>((ref) async {
  final Server server = ref.watch(configProvider.select((p) => p.currentServer));
  final ServerNotifier notifier = ref.read(serverProvider(server).notifier);

  final bool ready = await notifier.ensureExtraFiles(files: [GameFile.enemyHandbook.path]);
  if (!ready) {
    throw const FormatException('Enemy data not available (check your connection)');
  }

  final String raw = await notifier.getFile(GameFile.enemyHandbook.path);
  return compute(parseEnemyHandbook, raw);
},
  retry: dataProviderRetry,
);

/// Catálogo de entidades del servidor actual.
///
/// Necesita el handbook de enemigos (archivo extra) y el `character_table`
/// (que se carga con la lista de operadores).
final entityCatalogProvider = FutureProvider<List<CatalogEntry>>((ref) async {
  final EnemyHandbook handbook = await ref.watch(enemyHandbookProvider.future);

  // El character_table llega con la lista de operadores.
  await ref.watch(operatorListProvider.future);
  final Map<String, dynamic>? characterTable =
      ref.watch(cacheProvider.select((c) => c.cachedCharTable));
  if (characterTable == null) {
    throw const FormatException('Operator data not available');
  }

  return buildEntityCatalog(
    characterTable: characterTable,
    enemyHandbook: handbook.enemyData,
    options: ref.watch(
      configProvider.select(
        (p) => p.entityViewerOptions.copyWith(columns: 0),
      ),
    ),
  );
},
  retry: dataProviderRetry,
);

/// Entidad concreta por id, sin aplicar los filtros del visor.
final entityByIdProvider =
    FutureProvider.family<CatalogEntry?, String>((ref, String id) async {
  final EnemyHandbook handbook = await ref.watch(enemyHandbookProvider.future);
  await ref.watch(operatorListProvider.future);
  final Map<String, dynamic>? characterTable =
      ref.watch(cacheProvider.select((c) => c.cachedCharTable));
  if (characterTable == null) {
    throw const FormatException('Operator data not available');
  }
  return findEntityById(
    characterTable: characterTable,
    enemyHandbook: handbook.enemyData,
    id: id,
  );
},
  retry: dataProviderRetry,
);
