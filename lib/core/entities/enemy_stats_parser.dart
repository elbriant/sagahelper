import 'dart:convert';

import 'package:sagahelper/models/entities/enemy_stats.dart';

/// Parsea el `enemy_database.json` del gamedata.
///
/// Acepta las dos formas que hay en los servidores:
/// - `{ "<enemyId>": [ {"level": 0, "enemyData": {...}} ] }` (mirror sagapi).
/// - `{ "enemies": [ {"Key": "<enemyId>", "Value": [...]} ] }` (CN).
///
/// Se queda con la entrada `level: 0` (los valores base); si no está, la
/// primera. Los campos van envueltos en `{m_defined, m_value}`.
Map<String, EnemyStats> parseEnemyStats(String raw) {
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (_) {
    return const <String, EnemyStats>{};
  }
  if (decoded is! Map) return const <String, EnemyStats>{};

  final Map<String, EnemyStats> result = <String, EnemyStats>{};

  final Object? enemies = decoded['enemies'];
  if (enemies is List) {
    for (final Object? entry in enemies) {
      if (entry is! Map) continue;
      final Object? id = entry['Key'];
      if (id is! String) continue;
      final EnemyStats? stats = _statsOf(entry['Value']);
      if (stats != null) result[id] = stats;
    }
    return result;
  }

  for (final MapEntry<Object?, Object?> entry in decoded.entries) {
    final Object? id = entry.key;
    if (id is! String) continue;
    final EnemyStats? stats = _statsOf(entry.value);
    if (stats != null) result[id] = stats;
  }
  return result;
}

EnemyStats? _statsOf(Object? value) {
  if (value is! List || value.isEmpty) return null;

  Map? base;
  for (final Object? candidate in value) {
    if (candidate is Map && candidate['level'] == 0) {
      base = candidate;
      break;
    }
  }
  base ??= value.first is Map ? value.first as Map : null;
  if (base == null) return null;

  final Object? enemyData = base['enemyData'];
  if (enemyData is! Map) return null;
  final Object? attributes = enemyData['attributes'];
  if (attributes is! Map) return null;

  return EnemyStats(
    maxHp: _int(attributes['maxHp']) ?? 0,
    atk: _int(attributes['atk']) ?? 0,
    def: _int(attributes['def']) ?? 0,
    magicResistance: _double(attributes['magicResistance']) ?? 0,
    moveSpeed: _double(attributes['moveSpeed']) ?? 0,
    baseAttackTime: _double(attributes['baseAttackTime']) ?? 0,
    massLevel: _int(attributes['massLevel']) ?? 0,
  );
}

num? _value(Object? field) {
  if (field is! Map) return field is num ? field : null;
  if (field['m_defined'] == false) return null;
  final Object? value = field['m_value'];
  return value is num ? value : null;
}

int? _int(Object? field) => _value(field)?.toInt();

double? _double(Object? field) => _value(field)?.toDouble();
