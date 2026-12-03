import 'package:sagahelper/models/entities/enemy_stats.dart';

/// Letra de clase (SS…E) de cada stat, comparando el valor con los rangos de
/// `levelInfoList` del handbook.
///
/// Las letras no existen como dato en el gamedata: se derivan con
/// `min <= valor < max` (`max < 0` = sin techo).
Map<String, String> enemyClassLetters({
  required EnemyStats stats,
  required List<dynamic> levelInfoList,
}) {
  final Map<String, String> letters = <String, String>{
    'HP': classLetter(stats.maxHp, levelInfoList, 'maxHP'),
    'ATK': classLetter(stats.atk, levelInfoList, 'attack'),
    'DEF': classLetter(stats.def, levelInfoList, 'def'),
    'RES': classLetter(stats.magicResistance, levelInfoList, 'magicRes'),
    'Move speed': classLetter(stats.moveSpeed, levelInfoList, 'moveSpeed'),
    'Attack interval': classLetter(stats.baseAttackTime, levelInfoList, 'attackSpeed'),
  };
  letters.removeWhere((String _, String letter) => letter == '?');
  return letters;
}

/// Letra de un valor en una fila de `levelInfoList`; `?` si no cae en ningún rango.
String classLetter(num value, List<dynamic> levelInfoList, String rangeKey) {
  for (final dynamic row in levelInfoList) {
    if (row is! Map) continue;
    final Object? range = row[rangeKey];
    if (range is! Map) continue;
    final Object? min = range['min'];
    final Object? max = range['max'];
    if (min is! num || max is! num) continue;
    if (value >= min && (max < 0 || value < max)) {
      final Object? level = row['classLevel'];
      return level is String ? level : '?';
    }
  }
  return '?';
}
