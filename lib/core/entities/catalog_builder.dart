import 'package:sagahelper/core/entities/character_kinds.dart';
import 'package:sagahelper/core/global_data.dart';
import 'package:sagahelper/models/config/local_data_manager.dart';
import 'package:sagahelper/models/entities/catalog_entry.dart';
import 'package:sagahelper/models/entities/catalog_options.dart';
import 'package:sagahelper/utils/extensions.dart';

/// Construye el catálogo de entidades: enemigos del handbook más todo lo que
/// en `character_table` no es un operador jugable.
///
/// Es una función pura: no toca disco ni red. El `character_table` no se manda
/// a un isolate (son 14 MB decodificados: `compute` copiaría el mensaje).
List<CatalogEntry> buildEntityCatalog({
  required Map<String, dynamic> characterTable,
  required Map<String, dynamic> enemyHandbook,
  required CatalogOptions options,
}) {
  final List<CatalogEntry> entries = <CatalogEntry>[];

  if (options.kinds.contains(CatalogKind.enemy)) {
    entries.addAll(_buildEnemies(enemyHandbook, options));
  }
  if (options.kinds.contains(CatalogKind.token)) {
    entries.addAll(
        _buildFromCharacterTable(characterTable, CatalogKind.token, options),);
  }
  if (options.kinds.contains(CatalogKind.trap)) {
    entries.addAll(
        _buildFromCharacterTable(characterTable, CatalogKind.trap, options),);
  }
  if (options.kinds.contains(CatalogKind.unobtainableOperator)) {
    entries.addAll(
      _buildFromCharacterTable(
          characterTable, CatalogKind.unobtainableOperator, options,),
    );
  }

  return entries;
}

List<CatalogEntry> _buildEnemies(
  Map<String, dynamic> enemyHandbook,
  CatalogOptions options,
) {
  final Set<String> allIds = enemyHandbook.keys.toSet();
  final List<CatalogEntry> entries = <CatalogEntry>[];

  for (final MapEntry<String, dynamic> entry in enemyHandbook.entries) {
    final Map<String, dynamic> data = entry.value;

    final Object? hidden = data['hideInHandbook'];
    if (hidden == true && !options.showHiddenEnemies) continue;

    final String? variantOf = _variantBaseOf(entry.key, allIds);
    if (variantOf != null && !options.showVariants) continue;

    entries.add(_buildEnemy(entry.key, data, allIds));
  }

  return entries;
}

CatalogEntry _buildEnemy(
  String id,
  Map<String, dynamic> data,
  Set<String> allIds,
) {
  final Object? name = data['name'];
  final Object? description = data['description'];
  final Object? level = data['enemyLevel'];
  final Object? index = data['enemyIndex'];
  final Object? sortId = data['sortId'];

  return CatalogEntry(
    id: id,
    kind: CatalogKind.enemy,
    name: name is String ? name : id,
    description: description is String ? description : '',
    sortId: sortId is num ? sortId.toInt() : 0,
    rarity: 0,
    enemyLevel: level is String ? level : null,
    enemyIndex: index is String ? index : null,
    damageTypes: _stringList(data['damageType']),
    abilities: _abilityTexts(data['abilityList']),
    linkedEnemyIds: _linkedEnemyIds(data['linkEnemies']),
    variantOf: _variantBaseOf(id, allIds),
    imageUrl: '$kEnemyImgRepo/$id.png'.githubEncode(),
    imageFilename: '$id.png',
    imageType: CacheType.enemyImage,
  );
}

List<CatalogEntry> _buildFromCharacterTable(
  Map<String, dynamic> characterTable,
  CatalogKind kind,
  CatalogOptions options,
) {
  final List<CatalogEntry> entries = <CatalogEntry>[];
  int index = 0;

  for (final MapEntry<String, dynamic> entry in characterTable.entries) {
    index++;
    final String id = entry.key;
    final Map<String, dynamic> data = entry.value;

    final bool matches = switch (kind) {
      CatalogKind.token => id.startsWith('token'),
      CatalogKind.trap => id.startsWith('trap'),
      CatalogKind.unobtainableOperator =>
        id.startsWith('char') && !isObtainableOperatorEntry(id, data),
      CatalogKind.enemy => false,
    };
    if (!matches) continue;

    entries.add(_buildCharacterEntry(id, data, kind, index));
  }

  return entries;
}

CatalogEntry _buildCharacterEntry(
  String id,
  Map<String, dynamic> data,
  CatalogKind kind,
  int index,
) {
  final Object? name = data['name'];
  final Object? description = data['description'];
  final Object? profession = data['profession'];
  final Object? position = data['position'];
  final Object? sortIndex = data['sortIndex'];
  final ({int? maxLevel, Map<String, num> stats}) characterStats =
      _characterStats(data['phases']);

  return CatalogEntry(
    id: id,
    kind: kind,
    name: name is String ? name : id,
    description: description is String ? description : '',
    sortId: sortIndex is num ? sortIndex.toInt() : index,
    rarity: _rarityOf(data['rarity']),
    profession: profession is String ? profession : null,
    position: position is String ? position : null,
    tags: _stringList(data['tagList']),
    traits: _traitTexts(data['trait']),
    maxLevel: characterStats.maxLevel,
    stats: characterStats.stats,
    imageUrl: '$kTokenAvatarRepo/$id.png'.githubEncode(),
    imageFilename: '$id.png',
    imageType: CacheType.operatorAvatar,
  );
}

/// Rareza del `character_table` acotada al rango que pinta `rarityColors`.
int _rarityOf(Object? raw) {
  final int parsed = raw is String
      ? (int.tryParse(raw.replaceAll('TIER_', '')) ?? 1)
      : 1;
  return parsed.clamp(1, 6).toInt();
}

/// Resuelve una entidad por id sin aplicar los filtros del visor. Devuelve
/// `null` solo si el id no existe en ninguna de las dos tablas.
CatalogEntry? findEntityById({
  required Map<String, dynamic> characterTable,
  required Map<String, dynamic> enemyHandbook,
  required String id,
}) {
  final Object? enemy = enemyHandbook[id];
  if (enemy is Map<String, dynamic>) {
    return _buildEnemy(id, enemy, enemyHandbook.keys.toSet());
  }

  final Object? character = characterTable[id];
  if (character is! Map<String, dynamic>) return null;

  final CatalogKind? kind;
  if (id.startsWith('token')) {
    kind = CatalogKind.token;
  } else if (id.startsWith('trap')) {
    kind = CatalogKind.trap;
  } else if (id.startsWith('char') && !isObtainableOperatorEntry(id, character)) {
    kind = CatalogKind.unobtainableOperator;
  } else {
    kind = null;
  }
  if (kind == null) return null;

  return _buildCharacterEntry(id, character, kind, 0);
}

/// Id del enemigo base si este es una variante (`_2`, `_3`…).
String? _variantBaseOf(String id, Set<String> allIds) {
  final RegExpMatch? match = RegExp(r'^(.*)_\d+$').firstMatch(id);
  if (match == null) return null;
  final String base = match.group(1)!;
  return allIds.contains(base) ? base : null;
}

List<String> _stringList(Object? raw) {
  if (raw is! List) return const <String>[];
  return raw.whereType<String>().toList();
}

List<String> _traitTexts(Object? raw) {
  if (raw is! Map) return const <String>[];
  final Object? candidates = raw['candidates'];
  if (candidates is! List) return const <String>[];
  final List<String> texts = <String>[];
  for (final Object? candidate in candidates) {
    if (candidate is! Map) continue;
    // El gamedata usa `overrideDescripton` (sic) en traps y algunos operadores.
    final Object? text = candidate['text'] ?? candidate['overrideDescripton'];
    if (text is String && text.isNotEmpty) texts.add(text);
  }
  return texts;
}

/// Nivel máximo y stats del último keyframe de la última fase.
({int? maxLevel, Map<String, num> stats}) _characterStats(Object? rawPhases) {
  const ({int? maxLevel, Map<String, num> stats}) empty =
      (maxLevel: null, stats: <String, num>{});
  if (rawPhases is! List || rawPhases.isEmpty) return empty;

  final Object? lastPhase = rawPhases.last;
  if (lastPhase is! Map) return empty;

  final Object? maxLevel = lastPhase['maxLevel'];
  final int? parsedMaxLevel = maxLevel is num ? maxLevel.toInt() : null;
  final Object? frames = lastPhase['attributesKeyFrames'];
  if (frames is! List || frames.isEmpty) {
    return (maxLevel: parsedMaxLevel, stats: const <String, num>{});
  }

  final Object? lastFrame = frames.last;
  if (lastFrame is! Map) {
    return (maxLevel: parsedMaxLevel, stats: const <String, num>{});
  }

  final Object? attributes = lastFrame['data'];
  if (attributes is! Map) {
    return (maxLevel: parsedMaxLevel, stats: const <String, num>{});
  }

  final Map<String, num> stats = <String, num>{};
  void copy(String key, String output) {
    final Object? value = attributes[key];
    if (value is num) stats[output] = value;
  }

  copy('maxHp', 'hp');
  copy('atk', 'atk');
  copy('def', 'def');
  copy('magicResistance', 'res');
  copy('cost', 'cost');
  copy('blockCnt', 'block');
  copy('respawnTime', 'redeploy');
  copy('baseAttackTime', 'attackInterval');

  return (maxLevel: parsedMaxLevel, stats: stats);
}

List<String> _abilityTexts(Object? raw) {
  if (raw is! List) return const <String>[];
  final List<String> texts = <String>[];
  for (final Object? ability in raw) {
    if (ability is! Map) continue;
    final Object? text = ability['text'];
    if (text is String && text.isNotEmpty) texts.add(text);
  }
  return texts;
}

List<String> _linkedEnemyIds(Object? raw) {
  if (raw is! List) return const <String>[];
  final List<String> ids = <String>[];
  for (final Object? link in raw) {
    if (link is! Map) continue;
    final Object? id = link['id'] ?? link['enemyId'];
    if (id is String && !ids.contains(id)) ids.add(id);
  }
  return ids;
}
