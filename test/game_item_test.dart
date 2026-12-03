import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/models/items/game_item.dart';
import 'package:sagahelper/providers/item_table_provider.dart';

import 'fixtures/gamedata/fixtures.dart';

void main() {
  late Map<String, dynamic> sample;

  setUpAll(() {
    sample = loadGamedataFixture('item_table_sample.json');
  });

  group('parseItemTable', () {
    late ItemTableData table;

    setUp(() {
      table = parseItemTable(jsonEncode(sample));
    });

    test('lee los items del gamedata', () {
      expect(table.items.length, 7);
      expect(table.items.any((GameItem item) => item.id == '3301'), isTrue);
    });

    test('ordena por sortId', () {
      final List<int> sortIds = table.items.map((GameItem item) => item.sortId).toList();
      final List<int> sorted = List<int>.from(sortIds)..sort();
      expect(sortIds, sorted);
    });

    test('parsea la rareza TIER_n', () {
      final GameItem skillSummary = table.items.firstWhere((GameItem item) => item.id == '3301');
      expect(skillSummary.rarity, 2);
      expect(skillSummary.name, 'Skill Summary - 1');
      expect(skillSummary.iconId, 'MTL_SKILL1');
      expect(skillSummary.classifyType, 'MATERIAL');
      expect(skillSummary.isMaterial, isTrue);
    });

    test('una rareza inválida cae al valor por defecto', () {
      final GameItem broken = table.items.firstWhere((GameItem item) => item.id == '9999');
      expect(broken.rarity, 1);
      expect(broken.iconId, isNull);
    });

    test('guarda los ids de stage donde aparece', () {
      final GameItem withDrops = table.items.firstWhere((GameItem item) => item.id == '3301');
      expect(withDrops.stageDropIds, isNotEmpty);
      expect(withDrops.stageDropIds.first, 'wk_fly_1');
    });

    test('descarta las entradas sin nombre', () {
      final Map<String, dynamic> broken = {
        'items': {'1': {'rarity': 'TIER_1'}},
      };
      expect(parseItemTable(jsonEncode(broken)).items, isEmpty);
    });

    test('un JSON sin items devuelve una lista vacía', () {
      expect(parseItemTable(jsonEncode({'nope': {}})).items, isEmpty);
    });

    test('lee las tarjetas de EXP', () {
      expect(table.expCards, {'2001': 200, '2002': 400, '2003': 1000, '2004': 2000});
    });
  });

  group('ItemCategory', () {
    test('mapea los classifyType del gamedata', () {
      expect(ItemCategory.fromClassifyType('MATERIAL'), ItemCategory.material);
      expect(ItemCategory.fromClassifyType('CONSUME'), ItemCategory.consume);
      expect(ItemCategory.fromClassifyType('NORMAL'), ItemCategory.normal);
      expect(ItemCategory.fromClassifyType('NONE'), ItemCategory.none);
      expect(ItemCategory.fromClassifyType('WHATEVER'), isNull);
      expect(ItemCategory.fromClassifyType(null), isNull);
    });
  });
}
