import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/core/entities/class_letters.dart';
import 'package:sagahelper/core/entities/enemy_stats_parser.dart';
import 'package:sagahelper/models/entities/enemy_stats.dart';

import 'fixtures/gamedata/fixtures.dart';

void main() {
  late Map<String, dynamic> sample;

  setUpAll(() {
    sample = loadGamedataFixture('enemy_stats_sample.json');
  });

  group('parseEnemyStats (formato mirror: id → niveles)', () {
    late Map<String, EnemyStats> stats;

    setUp(() {
      stats = parseEnemyStats(jsonEncode(sample['mirror']));
    });

    test('lee los enemigos del archivo', () {
      expect(stats.keys, containsAll(<String>['enemy_1007_slime', 'enemy_1001_bigbo']));
    });

    test('usa la entrada level 0 y desenvuelve m_value', () {
      final EnemyStats slime = stats['enemy_1007_slime']!;
      expect(slime.maxHp, 550);
      expect(slime.atk, 130);
      expect(slime.def, 0);
      expect(slime.magicResistance, 0.0);
      expect(slime.moveSpeed, 1.0);
      expect(slime.baseAttackTime, 1.7);
      expect(slime.massLevel, 0);
    });

    test('elige level 0 aunque haya otro nivel antes', () {
      final Map<String, EnemyStats> stats = parseEnemyStats(
        jsonEncode(<String, dynamic>{
          'enemy_test': <dynamic>[
            <String, dynamic>{
              'level': 1,
              'enemyData': <String, dynamic>{
                'attributes': <String, dynamic>{'maxHp': 999},
              },
            },
            <String, dynamic>{
              'level': 0,
              'enemyData': <String, dynamic>{
                'attributes': <String, dynamic>{'maxHp': 100},
              },
            },
          ],
        }),
      );
      expect(stats['enemy_test']!.maxHp, 100);
    });

    test('sin level 0 usa la primera entrada', () {
      final Map<String, EnemyStats> stats = parseEnemyStats(
        jsonEncode(<String, dynamic>{
          'enemy_test': <dynamic>[
            <String, dynamic>{
              'level': 2,
              'enemyData': <String, dynamic>{
                'attributes': <String, dynamic>{'maxHp': 222},
              },
            },
            <String, dynamic>{
              'level': 3,
              'enemyData': <String, dynamic>{
                'attributes': <String, dynamic>{'maxHp': 333},
              },
            },
          ],
        }),
      );
      expect(stats['enemy_test']!.maxHp, 222);
    });

    test('lee un boss', () {
      final EnemyStats bigbo = stats['enemy_1001_bigbo']!;
      expect(bigbo.maxHp, 22000);
      expect(bigbo.atk, 1900);
      expect(bigbo.def, 800);
      expect(bigbo.magicResistance, 30.0);
      expect(bigbo.moveSpeed, 0.5);
      expect(bigbo.baseAttackTime, 6.0);
      expect(bigbo.massLevel, 4);
    });
  });

  group('parseEnemyStats (formato CN: {"enemies": [...]})', () {
    test('lee la lista Key/Value', () {
      final Map<String, EnemyStats> stats = parseEnemyStats(jsonEncode(sample['cn']));
      expect(stats.keys, contains('enemy_1007_slime'));
      expect(stats['enemy_1007_slime']!.maxHp, 550);
    });
  });

  group('parseEnemyStats tolerante', () {
    test('un JSON corrupto devuelve un mapa vacío', () {
      expect(parseEnemyStats('no es json'), isEmpty);
      expect(parseEnemyStats('[]'), isEmpty);
      expect(parseEnemyStats('{}'), isEmpty);
    });

    test('una entrada sin atributos se descarta', () {
      final Map<String, EnemyStats> stats = parseEnemyStats(
        jsonEncode(<String, dynamic>{
          'enemy_1': <dynamic>[
            <String, dynamic>{'level': 0, 'enemyData': <String, dynamic>{}},
          ],
        }),
      );
      expect(stats, isEmpty);
    });

    test('un atributo no definido vale 0', () {
      final Map<String, EnemyStats> stats = parseEnemyStats(
        jsonEncode(<String, dynamic>{
          'enemy_1': <dynamic>[
            <String, dynamic>{
              'level': 0,
              'enemyData': <String, dynamic>{
                'attributes': <String, dynamic>{
                  'maxHp': <String, dynamic>{'m_defined': false, 'm_value': 999},
                },
              },
            },
          ],
        }),
      );
      expect(stats['enemy_1']!.maxHp, 0);
    });
  });

  group('enemyClassLetters', () {
    test('deriva la letra de cada stat de los rangos del handbook', () {
      final Map<String, EnemyStats> stats = parseEnemyStats(jsonEncode(sample['mirror']));
      final List<dynamic> levels = sample['levelInfoList'] as List<dynamic>;

      final Map<String, String> slime = enemyClassLetters(
        stats: stats['enemy_1007_slime']!,
        levelInfoList: levels,
      );
      expect(slime['HP'], 'E');
      expect(slime['ATK'], 'E');
      expect(slime['Move speed'], 'A');
      expect(slime['Attack interval'], 'B+');

      final Map<String, String> bigbo = enemyClassLetters(
        stats: stats['enemy_1001_bigbo']!,
        levelInfoList: levels,
      );
      expect(bigbo['HP'], 'A');
      expect(bigbo['ATK'], 'A+');
      expect(bigbo['DEF'], 'B+');
      expect(bigbo['RES'], 'B+');
      expect(bigbo['Move speed'], 'C');
      expect(bigbo['Attack interval'], 'D');
    });

    test('sin rangos no hay letras', () {
      final Map<String, EnemyStats> stats = parseEnemyStats(jsonEncode(sample['mirror']));
      expect(
        enemyClassLetters(stats: stats['enemy_1007_slime']!, levelInfoList: const <dynamic>[]),
        isEmpty,
      );
    });
  });
}
