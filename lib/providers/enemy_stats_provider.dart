import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/core/entities/enemy_stats_parser.dart';
import 'package:sagahelper/models/entities/enemy_stats.dart';
import 'package:sagahelper/providers/config_provider.dart';
import 'package:sagahelper/providers/provider_retry.dart';
import 'package:sagahelper/providers/server_provider.dart';

/// Stats base de cada enemigo, por id.
///
/// Si el archivo no se puede descargar se devuelve un mapa vacío: el visor
/// funciona igual, solo que sin el bloque de stats.
final enemyStatsProvider = FutureProvider<Map<String, EnemyStats>>((ref) async {
  final Server server = ref.watch(configProvider.select((p) => p.currentServer));
  final ServerNotifier notifier = ref.read(serverProvider(server).notifier);

  final bool ready = await notifier.ensureExtraFiles(files: [GameFile.enemyStats.path]);
  if (!ready) return const <String, EnemyStats>{};

  final String raw = await notifier.getFile(GameFile.enemyStats.path);
  return compute(parseEnemyStats, raw);
},
  retry: dataProviderRetry,
);
