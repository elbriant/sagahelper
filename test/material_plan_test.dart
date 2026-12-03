import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:sagahelper/models/cache_data.dart';
import 'package:sagahelper/models/materials/material_bag.dart';
import 'package:sagahelper/models/materials/material_plan.dart';
import 'package:sagahelper/models/materials/material_plan_store.dart';
import 'package:sagahelper/models/materials/operator_plan_entry.dart';
import 'package:sagahelper/models/operator.dart';
import 'package:sagahelper/providers/cache_provider.dart';
import 'package:sagahelper/providers/material_plan_provider.dart';
import 'package:sagahelper/providers/material_totals_provider.dart';
import 'package:sagahelper/providers/operator_list_provider.dart';

import 'fixtures/gamedata/fixtures.dart';

class _TestCacheNotifier extends CacheNotifier {
  _TestCacheNotifier(this.data);

  final CacheData data;

  @override
  CacheData build() => data;
}

void main() {
  late Map<String, dynamic> character;
  late Map<String, dynamic> goldConst;
  late Map<String, dynamic> equipDict;
  late Map<String, dynamic> charEquip;

  setUpAll(() {
    character = loadGamedataFixture('amiya_character.json');
    goldConst = loadGamedataFixture('gamedata_const.json');
    final Map<String, dynamic> uniequip =
        loadGamedataFixture('uniequip_amiya.json');
    equipDict = uniequip['equipDict'] as Map<String, dynamic>;
    charEquip = uniequip['charEquip'] as Map<String, dynamic>;
  });

  Operator buildOperator() {
    return Operator.fromJson(
      'char_002_amiya',
      character,
      <String, dynamic>{},
      <String, dynamic>{'charWords': <String, dynamic>{}, 'voiceLangDict': <String, dynamic>{}},
      <String, dynamic>{},
      <String, dynamic>{},
      charEquip,
      <String, dynamic>{'infos': <String, dynamic>{}},
    );
  }

  group('OperatorPlanEntry.initial', () {
    test('arranca a élite y nivel máximos y sin subir skills ni módulos', () {
      final Operator operator = buildOperator();
      final OperatorPlanEntry entry = OperatorPlanEntry.initial(operator);

      expect(entry.operatorId, 'char_002_amiya');
      expect(entry.fromElite, 0);
      expect(entry.fromLevel, 1);
      expect(entry.toElite, 2);
      expect(entry.toLevel, 80);
      expect(entry.skillLevels, [1, 1, 1]);
      expect(entry.moduleStages, {'uniequip_001_amiya': 0, 'uniequip_002_amiya': 0});
    });
  });

  group('planEntryMaterials', () {
    test('suma promoción, nivel, skills y módulos', () {
      final Operator operator = buildOperator();
      final OperatorPlanEntry entry = OperatorPlanEntry(
        operatorId: operator.id,
        fromElite: 0,
        fromLevel: 1,
        toElite: 2,
        toLevel: 80,
        skillLevels: const <int>[7, 7, 7],
        moduleStages: const <String, int>{'uniequip_002_amiya': 1},
      );

      final MaterialBag bag = planEntryMaterials(
        operator: operator,
        entry: entry,
        goldConst: goldConst,
        equipDict: equipDict,
      );

      expect(bag.exp, 734400);
      expect(bag.lmd, 859325);
      expect(bag.items['3251'], 3);
      expect(bag.items['3253'], 3);
      expect(bag.items['3301'], 24);
      expect(bag.items['3303'], 18);
      expect(bag.items['mod_unlock_token'], 2);
      expect(bag.items['30034'], 3);
    });

    test('sin subir skills ni módulos solo cuenta nivel y promoción', () {
      final Operator operator = buildOperator();
      final OperatorPlanEntry entry = OperatorPlanEntry(
        operatorId: operator.id,
        fromElite: 0,
        fromLevel: 1,
        toElite: 0,
        toLevel: 50,
        skillLevels: const <int>[1, 1, 1],
        moduleStages: const <String, int>{'uniequip_002_amiya': 0},
      );

      final MaterialBag bag = planEntryMaterials(
        operator: operator,
        entry: entry,
        goldConst: goldConst,
        equipDict: equipDict,
      );

      expect(bag.exp, 24400);
      expect(bag.lmd, 26719);
      expect(bag.items, isEmpty);
    });
  });

  group('MaterialPlanNotifier', () {
    test('addOperator deduplica por id', () {
      final ProviderContainer container = ProviderContainer();
      addTearDown(container.dispose);
      final MaterialPlanNotifier notifier =
          container.read(materialPlanProvider.notifier);
      final Operator operator = buildOperator();

      notifier.addOperator(operator);
      notifier.addOperator(operator);

      expect(container.read(materialPlanProvider), hasLength(1));
      expect(container.read(materialPlanProvider).single.operatorId, operator.id);
    });

    test('removeOperator, updateOperator y clear', () {
      final ProviderContainer container = ProviderContainer();
      addTearDown(container.dispose);
      final MaterialPlanNotifier notifier =
          container.read(materialPlanProvider.notifier);
      final Operator operator = buildOperator();

      notifier.addOperator(operator);
      notifier.updateOperator(
        operator.id,
        (OperatorPlanEntry entry) => entry.copyWith(toLevel: 42),
      );
      expect(container.read(materialPlanProvider).single.toLevel, 42);

      notifier.removeOperator(operator.id);
      expect(container.read(materialPlanProvider), isEmpty);

      notifier.addOperator(operator);
      notifier.clear();
      expect(container.read(materialPlanProvider), isEmpty);
    });

    test('normaliza una entrada fuera de rango contra el operador', () {
      final Operator operator = buildOperator();
      const OperatorPlanEntry corrupt = OperatorPlanEntry(
        operatorId: 'char_002_amiya',
        fromElite: 9,
        fromLevel: 999,
        toElite: 9,
        toLevel: 999,
        skillLevels: <int>[99, 0],
        moduleStages: <String, int>{'uniequip_001_amiya': 9, 'ajeno': 2},
      );

      final OperatorPlanEntry normalized = corrupt.normalizedFor(operator);
      expect(normalized.toElite, 2);
      expect(normalized.toLevel, 80);
      expect(normalized.fromElite, 2);
      expect(normalized.fromLevel, 80);
      expect(normalized.skillLevels, <int>[10, 1, 1]);
      expect(
        normalized.moduleStages,
        <String, int>{'uniequip_001_amiya': 3, 'uniequip_002_amiya': 0},
      );
    });

    test('conserva el nivel de la élite de partida', () {
      final Operator operator = buildOperator();
      final OperatorPlanEntry base = OperatorPlanEntry.initial(operator);

      final OperatorPlanEntry fromE0 = base.copyWith(
        fromElite: 0,
        fromLevel: 40,
        toElite: 2,
        toLevel: 80,
      ).normalizedFor(operator);
      expect(fromE0.fromElite, 0);
      expect(fromE0.fromLevel, 40);

      final OperatorPlanEntry fromE1 = base.copyWith(
        fromElite: 1,
        fromLevel: 70,
        toElite: 2,
        toLevel: 80,
      ).normalizedFor(operator);
      expect(fromE1.fromElite, 1);
      expect(fromE1.fromLevel, 70);

      final OperatorPlanEntry sameElite = base.copyWith(
        fromElite: 2,
        fromLevel: 80,
        toElite: 2,
        toLevel: 50,
      ).normalizedFor(operator);
      expect(sameElite.fromElite, 2);
      expect(sameElite.fromLevel, 50);
    });
  });

  group('MaterialTotals', () {
    test('agrega el plan con los operadores y el gamedata actuales', () async {
      final Operator operator = buildOperator();
      final ProviderContainer container = ProviderContainer(
        overrides: [
          operatorListProvider.overrideWith(
            (ref) async => <Operator>[operator],
          ),
          cacheProvider.overrideWith(
            () => _TestCacheNotifier(
              CacheData(
                cachedGamedataConst: goldConst,
                cachedModInfoTable: <String, dynamic>{'equipDict': equipDict},
              ),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container.read(operatorListProvider.future);
      container.read(materialPlanProvider.notifier).addOperator(operator);

      final MaterialTotals totals = container.read(materialTotalsProvider);
      final MaterialBag expected = planEntryMaterials(
        operator: operator,
        entry: container.read(materialPlanProvider).single,
        goldConst: goldConst,
        equipDict: equipDict,
      );

      expect(totals.bag, expected);
      expect(totals.perOperator.keys.toList(), <String>[operator.id]);
      expect(totals, isNot(MaterialTotals.empty));
    });

    test('igualdad por valor', () {
      const MaterialTotals a = MaterialTotals(
        bag: MaterialBag(items: <String, int>{'1': 2}, lmd: 3),
        perOperator: <String, MaterialBag>{
          'op': MaterialBag(items: <String, int>{'1': 2}, lmd: 3),
        },
      );
      const MaterialTotals b = MaterialTotals(
        bag: MaterialBag(items: <String, int>{'1': 2}, lmd: 3),
        perOperator: <String, MaterialBag>{
          'op': MaterialBag(items: <String, int>{'1': 2}, lmd: 3),
        },
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(MaterialTotals.empty));
    });
  });

  Map<String, dynamic> validEntryJson() => <String, dynamic>{
        'id': 'char_002_amiya',
        'fromElite': 0,
        'fromLevel': 1,
        'toElite': 2,
        'toLevel': 80,
        'skillLevels': <int>[1, 1, 1],
        'moduleStages': <String, int>{'uniequip_001_amiya': 0},
      };

  group('OperatorPlanEntry JSON', () {
    test('ida y vuelta', () {
      final OperatorPlanEntry? read =
          OperatorPlanEntry.fromJson(validEntryJson());
      expect(read, isNotNull);
      expect(read!.operatorId, 'char_002_amiya');
      expect(read.fromElite, 0);
      expect(read.fromLevel, 1);
      expect(read.toElite, 2);
      expect(read.toLevel, 80);
      expect(read.skillLevels, <int>[1, 1, 1]);
      expect(read.moduleStages, <String, int>{'uniequip_001_amiya': 0});
    });

    test('descarta tipos y rangos inválidos', () {
      final Map<String, dynamic> valid = validEntryJson();
      expect(OperatorPlanEntry.fromJson(null), isNull);
      expect(
        OperatorPlanEntry.fromJson(<String, dynamic>{
          ...valid,
          'id': '',
        }),
        isNull,
      );
      expect(
        OperatorPlanEntry.fromJson(<String, dynamic>{
          ...valid,
          'fromLevel': '1',
        }),
        isNull,
      );
      expect(
        OperatorPlanEntry.fromJson(<String, dynamic>{
          ...valid,
          'skillLevels': <dynamic>[1, '2'],
        }),
        isNull,
      );
      expect(
        OperatorPlanEntry.fromJson(<String, dynamic>{
          ...valid,
          'skillLevels': <dynamic>[0],
        }),
        isNull,
      );
      expect(
        OperatorPlanEntry.fromJson(<String, dynamic>{
          ...valid,
          'moduleStages': <String, dynamic>{'mod': '0'},
        }),
        isNull,
      );
      expect(
        OperatorPlanEntry.fromJson(<String, dynamic>{
          ...valid,
          'toElite': 11,
        }),
        isNull,
      );
      expect(
        OperatorPlanEntry.fromJson(<String, dynamic>{
          ...valid,
          'toLevel': 201,
        }),
        isNull,
      );
      expect(
        OperatorPlanEntry.fromJson(<String, dynamic>{
          ...valid,
          'moduleStages': <String, int>{'mod': 4},
        }),
        isNull,
      );
    });
  });

  group('MaterialPlan', () {
    test('ida y vuelta', () {
      final OperatorPlanEntry entry =
          OperatorPlanEntry.fromJson(validEntryJson())!;
      final MaterialPlan plan = MaterialPlan(name: 'Build', entries: <OperatorPlanEntry>[entry]);
      final MaterialPlan? read = MaterialPlan.fromJson(plan.toJson());

      expect(read, isNotNull);
      expect(read!.name, 'Build');
      expect(read.entries.single.operatorId, 'char_002_amiya');
    });

    test('parseMaterialPlans descarta valores corruptos y duplicados', () {
      final List<MaterialPlan> plans = parseMaterialPlans(<dynamic>[
        'no es un plan',
        <String, dynamic>{'name': '  A  ', 'entries': <dynamic>[]},
        <String, dynamic>{'name': 'A', 'entries': <dynamic>[validEntryJson()]},
        <String, dynamic>{'name': 'B', 'entries': 'nope'},
        <String, dynamic>{'name': '', 'entries': <dynamic>[]},
        <String, dynamic>{'name': 'C', 'entries': <dynamic>['bad']},
      ]);

      expect(plans.length, 1);
      expect(plans.single.name, 'A');
      expect(plans.single.entries.length, 1);
    });
  });

  group('MaterialPlanStore', () {
    late Directory tempDir;
    late MaterialPlanStore store;

    setUp(() async {
      tempDir = Directory.systemTemp.createTempSync('sagahelper_plans_test');
      Hive.init(tempDir.path);
      store = MaterialPlanStore();
      await store.init();
    });

    tearDown(() async {
      await Hive.close();
      tempDir.deleteSync(recursive: true);
    });

    OperatorPlanEntry entry() => OperatorPlanEntry.fromJson(validEntryJson())!;

    test('guarda, sobrescribe por nombre y lee por servidor', () async {
      await store.save('en', MaterialPlan(name: '  Build  ', entries: <OperatorPlanEntry>[entry()]));
      expect(store.read('en').single.name, 'Build');

      await store.save(
        'en',
        MaterialPlan(name: 'Build', entries: <OperatorPlanEntry>[entry(), entry()]),
      );
      expect(store.read('en').length, 1);
      expect(store.read('en').single.entries.length, 2);

      await store.save('jp', MaterialPlan(name: 'JP', entries: <OperatorPlanEntry>[entry()]));
      expect(store.read('jp').single.name, 'JP');
      expect(store.read('en').single.name, 'Build');
    });

    test('borra un plan y todos los del servidor', () async {
      await store.save('en', MaterialPlan(name: 'A', entries: <OperatorPlanEntry>[entry()]));
      await store.save('en', MaterialPlan(name: 'B', entries: <OperatorPlanEntry>[entry()]));
      await store.save('jp', MaterialPlan(name: 'JP', entries: <OperatorPlanEntry>[entry()]));

      await store.remove('en', 'A');
      expect(
        store.read('en').map((MaterialPlan plan) => plan.name).toList(),
        <String>['B'],
      );

      await store.removeAll('en');
      expect(store.read('en'), isEmpty);
      expect(store.read('jp').single.name, 'JP');
    });

    test('descarta datos corruptos de la caja', () async {
      final Box<dynamic> box = Hive.box<dynamic>(MaterialPlanStore.boxName);
      await box.put('en', 'corrupto');
      expect(store.read('en'), isEmpty);

      await box.put('en', <dynamic>[
        'no es un plan',
        <String, dynamic>{'name': 'Valid', 'entries': <dynamic>[validEntryJson()]},
      ]);
      expect(store.read('en').single.name, 'Valid');
    });

    test('sin Hive disponible funciona en memoria', () async {
      final MaterialPlanStore memoryStore = MaterialPlanStore();
      expect(memoryStore.isAvailable, isFalse);

      await memoryStore.save(
        'en',
        MaterialPlan(name: 'Session', entries: <OperatorPlanEntry>[entry()]),
      );
      expect(memoryStore.read('en').single.name, 'Session');

      await memoryStore.remove('en', 'Session');
      expect(memoryStore.read('en'), isEmpty);
    });

    test('el notifier guarda, carga y borra', () async {
      final ProviderContainer container = ProviderContainer(
        overrides: [
          materialPlanStoreProvider.overrideWithValue(store),
        ],
      );
      addTearDown(container.dispose);

      final MaterialPlanNotifier notifier =
          container.read(materialPlanProvider.notifier);
      notifier.addOperator(buildOperator());
      expect(await notifier.savePlan('en', '  Build  '), isTrue);
      expect(notifier.savedPlans('en').single.name, 'Build');

      notifier.clear();
      expect(container.read(materialPlanProvider), isEmpty);
      notifier.loadPlan(notifier.savedPlans('en').single);
      expect(
        container.read(materialPlanProvider).single.operatorId,
        'char_002_amiya',
      );

      expect(await notifier.deletePlan('en', 'Build'), isTrue);
      expect(notifier.savedPlans('en'), isEmpty);
      expect(await notifier.deleteAllPlans('en'), isTrue);
    });
  });
}
