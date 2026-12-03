import 'package:flutter/foundation.dart';

/// Handbook de enemigos: los enemigos y los rangos de clase.
@immutable
class EnemyHandbook {
  const EnemyHandbook({required this.enemyData, required this.levelInfoList});

  /// `enemyData`: id de enemigo → datos del handbook.
  final Map<String, dynamic> enemyData;

  /// `levelInfoList`: rangos de stats por clase (SS…E) para derivar las letras.
  final List<dynamic> levelInfoList;
}
