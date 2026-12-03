import 'package:flutter/foundation.dart';

/// Categorías de items según `classifyType` del gamedata.
enum ItemCategory {
  material('MATERIAL', 'Materials'),
  consume('CONSUME', 'Consumable'),
  normal('NORMAL', 'Normal'),
  none('NONE', 'Other');

  const ItemCategory(this.classifyType, this.label);

  final String classifyType;
  final String label;

  static ItemCategory? fromClassifyType(String? classifyType) {
    for (final ItemCategory category in ItemCategory.values) {
      if (category.classifyType == classifyType) return category;
    }
    return null;
  }
}

/// Item del juego (tabla `item_table.json`).
@immutable
class GameItem {
  const GameItem({
    required this.id,
    required this.name,
    required this.rarity,
    required this.classifyType,
    required this.itemType,
    required this.sortId,
    this.iconId,
    this.description,
    this.usage,
    this.obtainApproach,
    this.stageDropIds = const <String>[],
  });

  final String id;
  final String name;

  /// Rareza (1-5). El gamedata la trae como `TIER_n`.
  final int rarity;

  final String classifyType;
  final String itemType;
  final int sortId;

  /// Nombre del icono en el repo de assets.
  final String? iconId;

  final String? description;
  final String? usage;
  final String? obtainApproach;

  /// Ids de los stages donde aparece como botín.
  final List<String> stageDropIds;

  bool get isMaterial => classifyType == ItemCategory.material.classifyType;

  ItemCategory? get category => ItemCategory.fromClassifyType(classifyType);

  /// Parsea un item del gamedata. Devuelve `null` si no es usable (sin nombre).
  static GameItem? fromJson(String id, Object? raw) {
    if (raw is! Map) return null;
    final Object? name = raw['name'];
    if (name is! String || name.isEmpty) return null;

    final Object? iconId = raw['iconId'];
    final Object? description = raw['description'];
    final Object? usage = raw['usage'];
    final Object? obtainApproach = raw['obtainApproach'];
    final Object? sortId = raw['sortId'];

    return GameItem(
      id: id,
      name: name,
      rarity: _rarityOf(raw['rarity']),
      classifyType: raw['classifyType'] is String ? raw['classifyType'] as String : ItemCategory.none.classifyType,
      itemType: raw['itemType'] is String ? raw['itemType'] as String : '',
      sortId: sortId is num ? sortId.toInt() : 0,
      iconId: iconId is String ? iconId : null,
      description: description is String ? description : null,
      usage: usage is String ? usage : null,
      obtainApproach: obtainApproach is String ? obtainApproach : null,
      stageDropIds: _stageDropsOf(raw['stageDropList']),
    );
  }

  static int _rarityOf(Object? raw) {
    if (raw is! String) return 1;
    final int parsed = int.tryParse(raw.replaceAll('TIER_', '')) ?? 1;
    return parsed.clamp(1, 5);
  }

  static List<String> _stageDropsOf(Object? raw) {
    if (raw is! List) return const <String>[];
    final List<String> ids = <String>[];
    for (final dynamic drop in raw) {
      if (drop is! Map) continue;
      final Object? stageId = drop['stageId'];
      if (stageId is String && !ids.contains(stageId)) ids.add(stageId);
    }
    return ids;
  }
}
