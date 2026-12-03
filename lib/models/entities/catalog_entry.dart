import 'package:flutter/foundation.dart';
import 'package:sagahelper/models/config/local_data_manager.dart';

/// Tipo de entrada del catálogo de entidades.
enum CatalogKind {
  enemy('Enemy'),
  token('Token'),
  trap('Trap'),
  unobtainableOperator('Operator');

  const CatalogKind(this.label);

  final String label;
}

/// Orden de la lista de entidades.
enum CatalogSort {
  handbook('Handbook'),
  name('Name'),
  creation('Creation'),
  rarity('Rarity');

  const CatalogSort(this.label);

  final String label;
}

/// Entrada del catálogo de entidades: enemigos, invocaciones, trampas y
/// operadores no obtenibles.
@immutable
class CatalogEntry {
  const CatalogEntry({
    required this.id,
    required this.kind,
    required this.name,
    required this.description,
    required this.sortId,
    required this.rarity,
    required this.imageUrl,
    required this.imageFilename,
    required this.imageType,
    this.enemyLevel,
    this.enemyIndex,
    this.profession,
    this.position,
    this.tags = const <String>[],
    this.traits = const <String>[],
    this.maxLevel,
    this.stats = const <String, num>{},
    this.damageTypes = const <String>[],
    this.abilities = const <String>[],
    this.linkedEnemyIds = const <String>[],
    this.variantOf,
  });

  final String id;
  final CatalogKind kind;
  final String name;
  final String description;

  /// Orden dentro del gamedata (los enemigos usan `sortId` del handbook).
  final int sortId;

  /// Rareza (0 para los enemigos, que no la tienen).
  final int rarity;

  final String imageUrl;
  final String imageFilename;
  final CacheType imageType;

  /// NORMAL / ELITE / BOSS (solo enemigos).
  final String? enemyLevel;

  /// Código del enemigo en el handbook ("B1", "11"…).
  final String? enemyIndex;

  /// Profesión del gamedata (TOKEN, TRAP…); vacía en los enemigos.
  final String? profession;

  /// Posición de despliegue del gamedata (MELEE, RANGED, ALL, NONE).
  final String? position;

  /// Etiquetas del gamedata (Robot, Healing…).
  final List<String> tags;

  /// Textos del trait del `character_table`.
  final List<String> traits;

  /// Nivel máximo de la última fase del `character_table`.
  final int? maxLevel;

  /// Stats base del último nivel: hp, atk, def, res, cost, block, redeploy y
  /// attackInterval.
  final Map<String, num> stats;

  final List<String> damageTypes;
  final List<String> abilities;
  final List<String> linkedEnemyIds;

  /// Id del enemigo base cuando este es una variante (`_2`, `_3`…).
  final String? variantOf;

  /// ¿Es una variante de otro enemigo?
  bool get isVariant => variantOf != null;
}
