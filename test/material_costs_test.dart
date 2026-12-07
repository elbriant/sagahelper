import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/core/materials/exp_cards.dart';
import 'package:sagahelper/core/materials/material_costs.dart';
import 'package:sagahelper/models/materials/material_bag.dart';
import 'package:sagahelper/models/materials/material_baseline.dart';
import 'package:sagahelper/models/materials/material_step.dart';

import 'fixtures/gamedata/fixtures.dart';

void main() {
  late Map<String, dynamic> character;
  late Map<String, dynamic> goldConst;
  late Map<String, dynamic> equipDict;

  setUpAll(() {
    character = loadGamedataFixture('amiya_character.json');
    goldConst = loadGamedataFixture('gamedata_const.json');
    equipDict = (loadGamedataFixture('uniequip_amiya.json')['equipDict']
        as Map<String, dynamic>);
  });

  List<dynamic> phases() => character['phases'] as List<dynamic>;
  List<dynamic> allSkillLvlup() => character['allSkillLvlup'] as List<dynamic>;
  int rarity() =>
      int.parse((character['rarity'] as String).replaceAll('TIER_', ''));

  MaterialBag elite(int from, int to) => eliteCost(
        phases: phases(),
        rarity: rarity(),
        goldConst: goldConst,
        fromElite: from,
        toElite: to,
      );

  MaterialBag level(int fromElite, int fromLevel, int toElite, int toLevel) =>
      levelCost(
        phases: phases(),
        goldConst: goldConst,
        fromElite: fromElite,
        fromLevel: fromLevel,
        toElite: toElite,
        toLevel: toLevel,
      );

  MaterialBag skill(int from, int to, {int skillIndex = 0}) {
    final List<dynamic> skills = character['skills'] as List<dynamic>;
    return skillCost(
      allSkillLvlup: allSkillLvlup(),
      specializeLevelUpData:
          skills[skillIndex]['specializeLevelUpData'] as List<dynamic>,
      fromLevel: from,
      toLevel: to,
    );
  }

  group('eliteCost', () {
    test('E0 a E1', () {
      final MaterialBag bag = elite(0, 1);
      expect(bag.items, {'3251': 3, '30062': 4, '30042': 4});
      expect(bag.lmd, 20000);
      expect(bag.exp, 0);
    });

    test('E1 a E2', () {
      final MaterialBag bag = elite(1, 2);
      expect(bag.items, {'3253': 3, '30014': 10, '30073': 10});
      expect(bag.lmd, 120000);
    });

    test('las dos promociones juntas', () {
      final MaterialBag bag = elite(0, 2);
      expect(bag.items, {
        '3251': 3,
        '30062': 4,
        '30042': 4,
        '3253': 3,
        '30014': 10,
        '30073': 10,
      });
      expect(bag.lmd, 140000);
    });

    test('sin promoción no hay coste', () {
      expect(elite(1, 1).isEmpty, isTrue);
    });

    test('rechaza rangos inválidos', () {
      expect(() => elite(1, 0), throwsArgumentError);
      expect(() => elite(0, 5), throwsArgumentError);
    });
  });

  group('levelCost', () {
    test('E0 de 1 a 50', () {
      final MaterialBag bag = level(0, 1, 0, 50);
      expect(bag.exp, 24400);
      expect(bag.lmd, 26719);
      expect(bag.items, isEmpty);
    });

    test('E1 de 1 a 70', () {
      final MaterialBag bag = level(1, 1, 1, 70);
      expect(bag.exp, 215000);
      expect(bag.lmd, 205228);
    });

    test('E2 de 1 a 80', () {
      final MaterialBag bag = level(2, 1, 2, 80);
      expect(bag.exp, 495000);
      expect(bag.lmd, 447378);
    });

    test('el camino completo suma las tres fases', () {
      final MaterialBag bag = level(0, 1, 2, 80);
      expect(bag.exp, 24400 + 215000 + 495000);
      expect(bag.lmd, 26719 + 205228 + 447378);
    });

    test('el tramo parcial 40→50 tiene EXP y LMD exactos', () {
      final MaterialBag partial = level(0, 40, 0, 50);
      expect(partial.exp, 8000);
      expect(partial.lmd, 12772);
      expect(partial.items, isEmpty);
    });

    test('rechaza un origen posterior al destino', () {
      expect(() => level(1, 40, 1, 20), throwsArgumentError);
      expect(() => level(1, 1, 0, 50), throwsArgumentError);
    });
  });

  group('progressCost', () {
    test('promociones más nivel', () {
      final MaterialBag bag = progressCost(
        phases: phases(),
        rarity: rarity(),
        goldConst: goldConst,
        fromElite: 0,
        fromLevel: 1,
        toElite: 2,
        toLevel: 80,
      );
      expect(bag.exp, 734400);
      expect(bag.lmd, 819325);
      expect(bag.items, isNotEmpty);
    });

    test('no cuenta los niveles ya hechos de la élite de partida', () {
      final MaterialBag bag = progressCost(
        phases: phases(),
        rarity: rarity(),
        goldConst: goldConst,
        fromElite: 1,
        fromLevel: 70,
        toElite: 2,
        toLevel: 80,
      );

      expect(bag, elite(1, 2) + level(2, 1, 2, 80));
      expect(bag, isNot(elite(1, 2) + level(1, 1, 2, 80)));
    });
  });

  group('skillCost', () {
    test('de 1 a 7', () {
      final MaterialBag bag = skill(1, 7);
      expect(bag.items, {
        '3301': 8,
        '30061': 4,
        '3302': 18,
        '30012': 4,
        '30022': 5,
        '30053': 4,
        '3303': 6,
        '30063': 2,
        '30023': 3,
      });
      expect(bag.lmd, 0);
    });

    test('la primera maestría', () {
      final MaterialBag bag = skill(7, 8);
      expect(bag.items, {'3303': 5, '30074': 3, '30053': 5});
    });

    test('de 1 a 10 incluye las tres maestrías', () {
      final MaterialBag bag = skill(1, 10);
      expect(bag.items['3303'], greaterThan(6));
      expect(bag.items.containsKey('30074'), isTrue);
      expect(bag.items.containsKey('30135'), isTrue);
    });

    test('sin subir nivel no hay coste', () {
      expect(skill(3, 3).isEmpty, isTrue);
    });

    test('rechaza niveles fuera de rango', () {
      expect(() => skill(1, 11), throwsArgumentError);
      expect(() => skill(0, 5), throwsArgumentError);
      expect(() => skill(5, 2), throwsArgumentError);
    });
  });

  group('moduleCost', () {
    test('la primera etapa de un módulo avanzado', () {
      final MaterialBag bag = moduleCost(
        equipInfo: equipDict['uniequip_002_amiya'] as Map<String, dynamic>,
        fromStage: 0,
        toStage: 1,
      );
      expect(bag.items, {'mod_unlock_token': 2, '30034': 3});
      expect(bag.lmd, 40000);
    });

    test('un módulo inicial no tiene coste', () {
      final MaterialBag bag = moduleCost(
        equipInfo: equipDict['uniequip_001_amiya'] as Map<String, dynamic>,
        fromStage: 0,
        toStage: 1,
      );
      expect(bag.isEmpty, isTrue);
    });

    test('rechaza un origen posterior al destino', () {
      expect(
        () => moduleCost(
          equipInfo: equipDict['uniequip_002_amiya'] as Map<String, dynamic>,
          fromStage: 2,
          toStage: 1,
        ),
        throwsArgumentError,
      );
    });
  });

  group('MaterialBag', () {
    test('sumar no muta las bolsas', () {
      const MaterialBag a = MaterialBag(items: {'1': 2}, lmd: 10, exp: 5);
      const MaterialBag b =
          MaterialBag(items: {'1': 3, '2': 1}, lmd: 1, exp: 2);
      final MaterialBag sum = a + b;
      expect(sum.items, {'1': 5, '2': 1});
      expect(sum.lmd, 11);
      expect(sum.exp, 7);
      expect(a.items, {'1': 2});
      expect(b.items, {'1': 3, '2': 1});
    });

    test('sumBags agrega varias bolsas', () {
      final MaterialBag total = sumBags([
        const MaterialBag(items: {'1': 1}, lmd: 5),
        const MaterialBag(items: {'1': 2, '2': 1}, lmd: 5, exp: 3),
      ]);
      expect(total.items, {'1': 3, '2': 1});
      expect(total.lmd, 10);
      expect(total.exp, 3);
    });
  });

  group('expCardsFor', () {
    const Map<String, int> cards = {
      '2001': 200,
      '2002': 400,
      '2003': 1000,
      '2004': 2000,
    };

    test('cero EXP no necesita tarjetas', () {
      expect(expCardsFor(0, cards), isEmpty);
    });

    test('una EXP exacta', () {
      expect(expCardsFor(24400, cards), {'2004': 12, '2002': 1});
    });

    test('el resto se redondea hacia arriba con la tarjeta pequeña', () {
      final Map<String, int> result = expCardsFor(1, cards);
      expect(result, {'2001': 1});
    });

    test('el desperdicio no pasa de la tarjeta pequeña menos uno', () {
      for (int exp = 1; exp < 5000; exp += 7) {
        final Map<String, int> result = expCardsFor(exp, cards);
        final int covered = result.entries.fold<int>(
          0,
          (int sum, MapEntry<String, int> e) => sum + e.value * cards[e.key]!,
        );
        expect(covered, greaterThanOrEqualTo(exp));
        expect(covered - exp, lessThan(200));
      }
    });

    test('sin tarjetas definidas no hay reparto', () {
      expect(expCardsFor(1000, const {}), isEmpty);
    });

    test('ignora tarjetas con valor cero o negativo', () {
      expect(expCardsFor(500, const {'bad': 0, '2002': 400}), {'2002': 2});
      expect(expCardsFor(100, const {'bad': -10}), isEmpty);
    });
  });

  group('skillLevelLabel', () {
    test('1-7 son números y 8-10 maestrías', () {
      expect(skillLevelLabel(1), '1');
      expect(skillLevelLabel(7), '7');
      expect(skillLevelLabel(8), 'M1');
      expect(skillLevelLabel(9), 'M2');
      expect(skillLevelLabel(10), 'M3');
    });
  });

  group('pasos por fase', () {
    test('progressSteps suma lo mismo que progressCost y va intercalado', () {
      final List<MaterialStep> steps = progressSteps(
        phases: phases(),
        rarity: rarity(),
        goldConst: goldConst,
        fromElite: 0,
        fromLevel: 1,
        toElite: 2,
        toLevel: 80,
      );

      expect(steps.first.label, 'E0 · Lv 1 → 50');
      expect(steps.map((MaterialStep step) => step.label), contains('Elite 1'));
      expect(steps.last.label, 'E2 · Lv 1 → 80');

      final MaterialBag sum =
          sumBags(steps.map((MaterialStep step) => step.bag));
      final MaterialBag total = progressCost(
        phases: phases(),
        rarity: rarity(),
        goldConst: goldConst,
        fromElite: 0,
        fromLevel: 1,
        toElite: 2,
        toLevel: 80,
      );
      expect(sum, total);
    });

    test('progressSteps marks account baseline completed and splits its phase',
        () {
      final List<MaterialStep> steps = progressSteps(
        phases: phases(),
        rarity: rarity(),
        goldConst: goldConst,
        fromElite: 0,
        fromLevel: 1,
        toElite: 2,
        toLevel: 80,
        baseline: const MaterialBaseline(elite: 2, level: 60),
      );

      expect(steps.first.label, 'E0 · Lv 1 → 50');
      expect(steps.first.completed, isTrue);
      expect(
        steps
            .firstWhere((MaterialStep step) => step.label == 'Elite 1')
            .completed,
        isTrue,
      );
      expect(
        steps
            .firstWhere(
              (MaterialStep step) => step.label == 'E1 · Lv 1 → 70',
            )
            .completed,
        isTrue,
      );
      expect(
        steps
            .firstWhere((MaterialStep step) => step.label == 'Elite 2')
            .completed,
        isTrue,
      );
      expect(steps.last.label, 'E2 · Lv 60 → 80');
      expect(steps.last.completed, isFalse);
      expect(steps.last.bag.isEmpty, isFalse);
      expect(
        steps
            .where((MaterialStep step) => step.completed)
            .every((MaterialStep step) => step.bag.isEmpty),
        isTrue,
      );
    });

    test('skillSteps: una entrada por transición y suma igual al total', () {
      final List<dynamic> mastery = (character['skills'] as List<dynamic>)[0]
          ['specializeLevelUpData'] as List<dynamic>;
      final List<MaterialStep> steps = skillSteps(
        allSkillLvlup: allSkillLvlup(),
        specializeLevelUpData: mastery,
        fromLevel: 1,
        toLevel: 10,
      );

      expect(steps.length, 9);
      expect(steps[6].label, '7 → M1');
      expect(steps[8].label, 'M2 → M3');

      final MaterialBag sum =
          sumBags(steps.map((MaterialStep step) => step.bag));
      expect(sum, skill(1, 10));
    });

    test('skillSteps marks completed levels through the account baseline', () {
      final List<dynamic> mastery = (character['skills'] as List<dynamic>)[0]
          ['specializeLevelUpData'] as List<dynamic>;
      final List<MaterialStep> steps = skillSteps(
        allSkillLvlup: allSkillLvlup(),
        specializeLevelUpData: mastery,
        fromLevel: 1,
        toLevel: 10,
        completedThrough: 7,
      );

      expect(steps[0].completed, isTrue);
      expect(steps[5].completed, isTrue);
      expect(steps[6].label, '7 → M1');
      expect(steps[6].completed, isFalse);
      expect(
        steps
            .where((MaterialStep step) => step.completed)
            .every((MaterialStep step) => step.bag.isEmpty),
        isTrue,
      );
    });

    test('moduleSteps marks completed stages through the account baseline', () {
      final List<MaterialStep> steps = moduleSteps(
        equipInfo: equipDict['uniequip_002_amiya'] as Map<String, dynamic>,
        fromStage: 0,
        toStage: 3,
        completedThrough: 2,
      );

      expect(steps[0].completed, isTrue);
      expect(steps[1].completed, isTrue);
      expect(steps[2].completed, isFalse);
      expect(steps[2].bag.isEmpty, isFalse);
    });

    test('sin baseline no marca completado el tramo inicial', () {
      final List<MaterialStep> steps = progressSteps(
        phases: phases(),
        rarity: rarity(),
        goldConst: goldConst,
        fromElite: 0,
        fromLevel: 35,
        toElite: 0,
        toLevel: 50,
      );

      expect(steps, hasLength(1));
      expect(steps.single.label, 'E0 · Lv 35 → 50');
      expect(steps.single.completed, isFalse);
      expect(steps.single.bag.isEmpty, isFalse);
    });

    test('un baseline de una élite anterior no marca completada la partida',
        () {
      final List<MaterialStep> steps = progressSteps(
        phases: phases(),
        rarity: rarity(),
        goldConst: goldConst,
        fromElite: 1,
        fromLevel: 1,
        toElite: 2,
        toLevel: 80,
        baseline: const MaterialBaseline(elite: 0, level: 50),
      );

      final MaterialStep firstLevel = steps.firstWhere(
        (MaterialStep step) => step.label == 'E1 · Lv 1 → 70',
      );
      expect(firstLevel.completed, isFalse);
      expect(firstLevel.bag.isEmpty, isFalse);
    });

    test('progressSteps con fases vacías no lanza', () {
      expect(
        progressSteps(
          phases: const <dynamic>[],
          rarity: 3,
          goldConst: goldConst,
          fromElite: 0,
          fromLevel: 1,
          toElite: 0,
          toLevel: 1,
        ),
        isEmpty,
      );
    });

    test('moduleSteps: una entrada por etapa y suma igual al total', () {
      final Map<String, dynamic> equip =
          equipDict['uniequip_002_amiya'] as Map<String, dynamic>;
      final List<MaterialStep> steps = moduleSteps(
        equipInfo: equip,
        fromStage: 0,
        toStage: 3,
      );

      expect(steps.length, 3);
      expect(
        steps.map((MaterialStep step) => step.label),
        <String>['Stage 1', 'Stage 2', 'Stage 3'],
      );
      expect(
        sumBags(steps.map((MaterialStep step) => step.bag)),
        moduleCost(equipInfo: equip, fromStage: 0, toStage: 3),
      );
    });
  });

  group('clampedBaseline', () {
    int maxLevelOf(int elite) {
      final Object? phase = phases()[elite];
      final Object? maxLevel = phase is Map ? phase['maxLevel'] : null;
      return maxLevel is num && maxLevel > 0 ? maxLevel.toInt() : 1;
    }

    test('acota el origen al objetivo', () {
      final MaterialBaseline start = clampedBaseline(
        baseline: const MaterialBaseline(elite: 5, level: 999),
        toElite: 2,
        toLevel: 80,
        maxLevelOf: maxLevelOf,
      );
      expect(start.elite, 2);
      expect(start.level, 80);
    });

    test('conserva el nivel de la élite de partida', () {
      final MaterialBaseline fromE0 = clampedBaseline(
        baseline: const MaterialBaseline(elite: 0, level: 40),
        toElite: 2,
        toLevel: 80,
        maxLevelOf: maxLevelOf,
      );
      expect(fromE0.elite, 0);
      expect(fromE0.level, 40);

      final MaterialBaseline fromE1 = clampedBaseline(
        baseline: const MaterialBaseline(elite: 1, level: 70),
        toElite: 2,
        toLevel: 80,
        maxLevelOf: maxLevelOf,
      );
      expect(fromE1.elite, 1);
      expect(fromE1.level, 70);
    });

    test('baja el nivel si el objetivo es menor en la misma élite', () {
      final MaterialBaseline start = clampedBaseline(
        baseline: const MaterialBaseline(elite: 2, level: 80),
        toElite: 2,
        toLevel: 50,
        maxLevelOf: maxLevelOf,
      );
      expect(start.elite, 2);
      expect(start.level, 50);
    });
  });
}
