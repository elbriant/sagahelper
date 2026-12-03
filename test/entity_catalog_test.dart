import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/components/entities/entity_tile.dart';
import 'package:sagahelper/core/entities/catalog_builder.dart';
import 'package:sagahelper/models/config/local_data_manager.dart';
import 'package:sagahelper/models/entities/catalog_entry.dart';
import 'package:sagahelper/models/entities/catalog_options.dart';

import 'fixtures/gamedata/fixtures.dart';

void main() {
  late Map<String, dynamic> enemyData;
  late Map<String, dynamic> characterTable;

  setUpAll(() {
    final Map<String, dynamic> sample =
        loadGamedataFixture('entity_sample.json');
    enemyData = sample['enemyData'] as Map<String, dynamic>;
    characterTable = sample['characterTable'] as Map<String, dynamic>;
  });

  List<CatalogEntry> build(CatalogOptions options) {
    return buildEntityCatalog(
      characterTable: characterTable,
      enemyHandbook: enemyData,
      options: options,
    );
  }

  CatalogEntry? byId(List<CatalogEntry> entries, String id) {
    for (final CatalogEntry entry in entries) {
      if (entry.id == id) return entry;
    }
    return null;
  }

  group('buildEntityCatalog', () {
    test('por defecto: enemigos, tokens y operadores no obtenibles', () {
      final List<CatalogEntry> entries = build(CatalogOptions.defaults);
      final List<String> ids = entries.map((CatalogEntry e) => e.id).toList();

      expect(ids, contains('enemy_1007_slime'));
      expect(ids, contains('token_10002_kalts_mon3tr'));
      expect(ids, contains('char_504_rguard'));
      expect(ids, isNot(contains('trap_001_crate')));
      expect(ids, isNot(contains('enemy_1265_durcar')));
      expect(ids, isNot(contains('char_002_amiya')));
      expect(entries.length, 5);
    });

    test('las trampas aparecen si se piden', () {
      final List<CatalogEntry> entries = build(
        CatalogOptions.defaults.copyWith(
          kinds: <CatalogKind>{...CatalogOptions.defaults.kinds, CatalogKind.trap},
        ),
      );
      expect(byId(entries, 'trap_001_crate'), isNotNull);
      expect(entries.length, 6);
    });

    test('las variantes se pueden ocultar', () {
      final List<CatalogEntry> entries = build(
        CatalogOptions.defaults.copyWith(showVariants: false),
      );
      expect(byId(entries, 'enemy_1007_slime'), isNotNull);
      expect(byId(entries, 'enemy_1007_slime_2'), isNull);
    });

    test('los enemigos ocultos se pueden mostrar', () {
      final List<CatalogEntry> entries = build(
        CatalogOptions.defaults.copyWith(showHiddenEnemies: true),
      );
      expect(byId(entries, 'enemy_1265_durcar'), isNotNull);
    });

    test('una variante apunta a su enemigo base', () {
      final CatalogEntry? variant = byId(build(CatalogOptions.defaults), 'enemy_1007_slime_2');
      expect(variant, isNotNull);
      expect(variant!.variantOf, 'enemy_1007_slime');
      expect(variant.isVariant, isTrue);
    });

    test('un enemigo que no es variante no tiene base', () {
      final CatalogEntry? base = byId(build(CatalogOptions.defaults), 'enemy_1007_slime');
      expect(base!.variantOf, isNull);
      expect(base.isVariant, isFalse);
    });

    test('los enemigos guardan nivel, tipo de daño e habilidades', () {
      final CatalogEntry? boss = byId(build(CatalogOptions.defaults), 'enemy_1001_bigbo');
      expect(boss!.enemyLevel, 'BOSS');
      expect(boss.enemyIndex, isNotNull);
      expect(boss.damageTypes, isNotEmpty);
    });

    test('los tokens y trampas guardan su rareza y profesión', () {
      final CatalogEntry? token = byId(build(CatalogOptions.defaults), 'token_10002_kalts_mon3tr');
      expect(token!.kind, CatalogKind.token);
      expect(token.profession, 'TOKEN');
      expect(token.rarity, greaterThan(0));
    });

    test('el tipo de cada entrada es el correcto', () {
      final List<CatalogEntry> entries = build(CatalogOptions.defaults);
      expect(byId(entries, 'enemy_1007_slime')!.kind, CatalogKind.enemy);
      expect(byId(entries, 'token_10002_kalts_mon3tr')!.kind, CatalogKind.token);
      expect(byId(entries, 'char_504_rguard')!.kind, CatalogKind.unobtainableOperator);
    });

    test('acota la rareza al rango de colores', () {
      final List<CatalogEntry> entries = buildEntityCatalog(
        characterTable: <String, dynamic>{
          'token_high': <String, dynamic>{
            'name': 'High',
            'rarity': 'TIER_99',
          },
          'token_low': <String, dynamic>{
            'name': 'Low',
            'rarity': 'TIER_0',
          },
        },
        enemyHandbook: const <String, dynamic>{},
        options: CatalogOptions.defaults,
      );

      expect(byId(entries, 'token_high')!.rarity, 6);
      expect(byId(entries, 'token_low')!.rarity, 1);
    });

    test('extrae posición, tags, trait y stats del character_table', () {
      final List<CatalogEntry> entries = buildEntityCatalog(
        characterTable: <String, dynamic>{
          'token_test': <String, dynamic>{
            'name': 'Test Drone',
            'description': '',
            'sortIndex': 1,
            'rarity': 'TIER_5',
            'profession': 'TOKEN',
            'position': 'ALL',
            'tagList': <String>['Robot', 'Healing'],
            'trait': <String, dynamic>{
              'candidates': <dynamic>[
                <String, dynamic>{'text': 'Cannot be attacked'},
                <String, dynamic>{'overrideDescripton': 'Rolls a die'},
              ],
            },
            'phases': <dynamic>[
              <String, dynamic>{
                'maxLevel': 50,
                'attributesKeyFrames': <dynamic>[
                  <String, dynamic>{
                    'level': 1,
                    'data': <String, dynamic>{'maxHp': 100},
                  },
                  <String, dynamic>{
                    'level': 50,
                    'data': <String, dynamic>{
                      'maxHp': 1000,
                      'atk': 55,
                      'def': 0,
                      'magicResistance': 0.0,
                      'cost': 5,
                      'blockCnt': 0,
                      'respawnTime': 5.0,
                      'baseAttackTime': 0.5,
                    },
                  },
                ],
              },
            ],
          },
        },
        enemyHandbook: const <String, dynamic>{},
        options: CatalogOptions.defaults,
      );

      final CatalogEntry token = entries.single;
      expect(token.position, 'ALL');
      expect(token.tags, <String>['Robot', 'Healing']);
      expect(token.traits, <String>['Cannot be attacked', 'Rolls a die']);
      expect(token.maxLevel, 50);
      expect(token.stats['hp'], 1000);
      expect(token.stats['atk'], 55);
      expect(token.stats['attackInterval'], 0.5);
    });
  });

  group('findEntityById', () {
    test('resuelve una trampa filtrada', () {
      final CatalogEntry? entry = findEntityById(
        characterTable: characterTable,
        enemyHandbook: enemyData,
        id: 'trap_001_crate',
      );
      expect(entry?.kind, CatalogKind.trap);
    });

    test('resuelve un enemigo oculto', () {
      final CatalogEntry? entry = findEntityById(
        characterTable: characterTable,
        enemyHandbook: enemyData,
        id: 'enemy_1265_durcar',
      );
      expect(entry?.kind, CatalogKind.enemy);
      expect(entry?.id, 'enemy_1265_durcar');
    });

    test('un id inexistente devuelve null', () {
      expect(
        findEntityById(
          characterTable: characterTable,
          enemyHandbook: enemyData,
          id: 'no_existe',
        ),
        isNull,
      );
    });
  });

  group('CatalogOptions', () {
    test('los valores por defecto son los acordados', () {
      expect(CatalogOptions.defaults.kinds, contains(CatalogKind.enemy));
      expect(CatalogOptions.defaults.kinds, contains(CatalogKind.token));
      expect(CatalogOptions.defaults.kinds, contains(CatalogKind.unobtainableOperator));
      expect(CatalogOptions.defaults.kinds, isNot(contains(CatalogKind.trap)));
      expect(CatalogOptions.defaults.showVariants, isTrue);
      expect(CatalogOptions.defaults.showHiddenEnemies, isFalse);
    });

    test('un JSON corrupto cae en los valores por defecto', () {
      expect(CatalogOptions.fromJsonString(null).kinds, CatalogOptions.defaults.kinds);
      expect(CatalogOptions.fromJsonString('no es json').kinds, CatalogOptions.defaults.kinds);
      expect(CatalogOptions.fromJsonString('{}').kinds, CatalogOptions.defaults.kinds);
      expect(
        CatalogOptions.fromJsonString('{"kinds":["BASURA"]}').kinds,
        CatalogOptions.defaults.kinds,
      );
    });

    test('ida y vuelta por JSON', () {
      const CatalogOptions options = CatalogOptions(
        kinds: <CatalogKind>{CatalogKind.enemy, CatalogKind.trap},
        showVariants: false,
        showHiddenEnemies: true,
        columns: 6,
      );
      final CatalogOptions read = CatalogOptions.fromJsonString(options.toJsonString());
      expect(read, options);
      expect(read.kinds, options.kinds);
      expect(read.showVariants, isFalse);
      expect(read.showHiddenEnemies, isTrue);
      expect(read.columns, 6);
    });

    test('igualdad por valor, incluido el conjunto de tipos', () {
      const CatalogOptions a = CatalogOptions(
        kinds: <CatalogKind>{CatalogKind.enemy, CatalogKind.trap},
        showVariants: true,
        showHiddenEnemies: false,
        columns: 4,
      );
      const CatalogOptions b = CatalogOptions(
        kinds: <CatalogKind>{CatalogKind.trap, CatalogKind.enemy},
        showVariants: true,
        showHiddenEnemies: false,
        columns: 4,
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(a.copyWith(columns: 5)));
      expect(a, isNot(a.copyWith(showVariants: false)));
      expect(
        a,
        isNot(a.copyWith(kinds: <CatalogKind>{CatalogKind.enemy})),
      );
    });

    test('quitar las columnas no cambia el resto de la configuración', () {
      const CatalogOptions options = CatalogOptions(
        kinds: <CatalogKind>{CatalogKind.enemy},
        showVariants: false,
        showHiddenEnemies: true,
        columns: 7,
      );
      final CatalogOptions filtersOnly = options.copyWith(columns: 0);
      expect(filtersOnly.kinds, options.kinds);
      expect(filtersOnly.showVariants, options.showVariants);
      expect(filtersOnly.showHiddenEnemies, options.showHiddenEnemies);
      expect(filtersOnly.columns, 0);
    });
  });

  group('entityBorderColor', () {
    test('acota la rareza fuera de rango', () {
      const CatalogEntry entry = CatalogEntry(
        id: 'char_test',
        kind: CatalogKind.unobtainableOperator,
        name: 'Test',
        description: '',
        sortId: 0,
        rarity: 99,
        imageUrl: '',
        imageFilename: 'test.png',
        imageType: CacheType.operatorAvatar,
      );
      expect(() => entityBorderColor(entry), returnsNormally);
    });
  });
}
