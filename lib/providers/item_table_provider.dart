import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/models/items/game_item.dart';
import 'package:sagahelper/providers/config_provider.dart';
import 'package:sagahelper/providers/provider_retry.dart';
import 'package:sagahelper/providers/server_provider.dart';

/// Tabla de items del servidor actual.
@immutable
class ItemTableData {
  const ItemTableData({required this.items, required this.expCards});

  final List<GameItem> items;

  /// EXP que aporta cada tarjeta de EXP (id de item → EXP).
  final Map<String, int> expCards;
}

/// Parsea la tabla de items (isolate: el JSON pesa ~1,7 MB).
///
/// Debe ser top-level para poder mandarla a `compute`.
ItemTableData parseItemTable(String raw) {
  final Object? decoded = jsonDecode(raw);
  if (decoded is! Map) {
    return const ItemTableData(items: <GameItem>[], expCards: <String, int>{});
  }

  final Object? items = decoded['items'];
  final List<GameItem> result = <GameItem>[];
  if (items is Map) {
    for (final MapEntry<Object?, Object?> entry in items.entries) {
      final Object? id = entry.key;
      if (id is! String) continue;
      final GameItem? item = GameItem.fromJson(id, entry.value);
      if (item != null) result.add(item);
    }
    result.sort((GameItem a, GameItem b) => a.sortId.compareTo(b.sortId));
  }

  return ItemTableData(items: result, expCards: parseExpCards(decoded));
}

/// Tarjetas de EXP de la tabla (`expItems`): id → EXP que aporta.
Map<String, int> parseExpCards(Object? decoded) {
  if (decoded is! Map) return const <String, int>{};
  final Object? expItems = decoded['expItems'];
  if (expItems is! Map) return const <String, int>{};

  final Map<String, int> cards = <String, int>{};
  for (final MapEntry<Object?, Object?> entry in expItems.entries) {
    final Object? id = entry.key;
    if (id is! String || entry.value is! Map) continue;
    final Object? gainExp = (entry.value as Map)['gainExp'];
    if (gainExp is num) cards[id] = gainExp.toInt();
  }
  return cards;
}

/// Descarga (si hace falta) la tabla de items del servidor.
///
/// Es la fase de red: mientras está en curso la pantalla avisa con el saga.
/// El parseo posterior ya es local.
final itemTableDownloadProvider = FutureProvider<bool>((ref) async {
  final Server server = ref.watch(configProvider.select((p) => p.currentServer));
  final ServerNotifier notifier = ref.read(serverProvider(server).notifier);
  return notifier.ensureExtraFiles(files: [GameFile.itemTable.path]);
},
  retry: dataProviderRetry,
);

/// Items del servidor actual (parseo local del JSON ya descargado).
final itemTableProvider = FutureProvider<ItemTableData>((ref) async {
  final Server server = ref.watch(configProvider.select((p) => p.currentServer));
  final ServerNotifier notifier = ref.read(serverProvider(server).notifier);

  // Se pide el archivo aquí (y no el future del provider de descarga) para
  // que esta fase termine sí o sí: la descarga en vuelo se comparte.
  final bool ready = await notifier.ensureExtraFiles(files: [GameFile.itemTable.path]);
  if (!ready) {
    throw const FormatException('Item data not available (check your connection)');
  }

  final String raw = await notifier.getFile(GameFile.itemTable.path);
  final ItemTableData table = await compute(parseItemTable, raw);
  if (table.items.isEmpty) {
    throw const FormatException('Item data is empty');
  }
  return table;
},
  retry: dataProviderRetry,
);
