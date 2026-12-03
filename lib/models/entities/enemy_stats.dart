import 'package:flutter/foundation.dart';

/// Stats base de un enemigo (entrada `level: 0` del `enemy_database`).
@immutable
class EnemyStats {
  const EnemyStats({
    required this.maxHp,
    required this.atk,
    required this.def,
    required this.magicResistance,
    required this.moveSpeed,
    required this.baseAttackTime,
    required this.massLevel,
  });

  final int maxHp;
  final int atk;
  final int def;

  /// Resistencia mágica en % (0-100).
  final double magicResistance;

  final double moveSpeed;

  /// Segundos entre ataques (el "attackSpeed" del gamedata).
  final double baseAttackTime;

  final int massLevel;
}
