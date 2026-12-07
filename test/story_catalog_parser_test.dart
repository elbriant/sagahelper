import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/core/stories/story_catalog_parser.dart';
import 'package:sagahelper/models/stories/story_catalog.dart';

import 'fixtures/story/fixtures.dart';

void main() {
  late StoryCatalog catalog;

  setUpAll(() {
    catalog = parseStoryCatalog(<String>[
      readStoryFixture('catalog_review.json'),
      readStoryFixture('catalog_table.json'),
    ]);
  });

  group('parseStoryCatalog curated groups', () {
    test('classifies every group kind', () {
      expect(
        catalog.curated.map((StoryGroup group) => group.kind).toList(),
        <StoryGroupKind>[
          StoryGroupKind.mainline,
          StoryGroupKind.mainline,
          StoryGroupKind.activity,
          StoryGroupKind.activity,
          StoryGroupKind.miniActivity,
          StoryGroupKind.miniActivity,
          StoryGroupKind.operatorRecord,
          StoryGroupKind.operatorRecord,
        ],
      );
    });

    test(
        'orders mainline numerically, events by startTime and records by title',
        () {
      expect(
        catalog.curated.map((StoryGroup group) => group.id).toList(),
        <String>[
          'main_2',
          'main_10',
          'act_new',
          'act_old',
          'mini_1',
          'mini_2',
          'record_alpha',
          'record_zulu',
        ],
      );
    });

    test('keeps startTime and falls back to -1 when absent', () {
      expect(catalog.groupById['act_new']!.startTime, 1700000000);
      expect(catalog.groupById['main_2']!.startTime, -1);
      expect(catalog.groupById['record_alpha']!.startTime, -1);
    });

    test('skips groups without usable parts', () {
      expect(catalog.groupById.containsKey('empty_group'), isFalse);
      expect(catalog.groupById.containsKey('only_missing_txt'), isFalse);
      expect(catalog.curated.length, 8);
    });

    test('skips unlocks without a storyTxt', () {
      expect(catalog.partById.containsKey('main_10_missing_txt'), isFalse);
      expect(catalog.partById.containsKey('main_10_empty_txt'), isFalse);
    });

    test('deduplicates parts by storyId', () {
      final List<StoryPart> parts = catalog.groupById['main_10']!.parts;
      expect(
        parts.where((StoryPart part) => part.id == 'main_10_1').length,
        1,
      );
      expect(
        catalog.partById['main_10_1']!.storyTxt,
        'obt/main/level_main_10-01_beg',
      );
      expect(catalog.partById.containsKey('main_10_1'), isTrue);
    });

    test('sorts parts by storySort and falls back to the unlock index', () {
      expect(
        catalog.groupById['main_10']!.parts.map((StoryPart part) => part.id),
        <String>['main_10_0', 'main_10_1', 'main_10_2'],
      );
      expect(
        catalog.groupById['main_2']!.parts.map((StoryPart part) => part.id),
        <String>['main_2_1', 'main_2_2'],
      );
    });

    test('preserves uppercase paths and normalizes prefixes and .txt', () {
      expect(
        catalog.partById['main_2_1']!.storyTxt,
        'OBT/MAIN/LEVEL_MAIN_02-01_BEG',
      );
      expect(
        catalog.partById['main_10_0']!.storyTxt,
        'obt/main/level_main_10-00_END',
      );
      expect(
        catalog.partById['main_10_2']!.storyTxt,
        'obt/main/level_main_10-02',
      );
    });

    test('falls back the name to the part id and keeps code and tag', () {
      final StoryPart part = catalog.partById['main_10_2']!;
      expect(part.name, 'main_10_2');
      expect(part.code, '');
      expect(part.tag, '');
      expect(part.subtitle, '');

      final StoryPart documented = catalog.partById['main_10_1']!;
      expect(documented.name, 'Part B');
      expect(documented.code, '10-1');
      expect(documented.tag, 'Main');
      expect(documented.subtitle, '10-1 · Main');
    });

    test('builds the group and part lookup maps', () {
      expect(catalog.groupById['main_10']!.parts.length, 3);
      expect(catalog.partById['main_10_1']!.groupId, 'main_10');
      expect(catalog.partById.length, 20);
    });
  });

  group('parseStoryCatalog extra scripts', () {
    test('groups extras by folder with readable titles', () {
      expect(
        catalog.extraFolders.map((StoryFolder folder) => folder.key).toList(),
        <String>[
          'activities/act1autochess',
          'obt/guide',
          'obt/roguelike',
          'obt/sandboxperm',
          'obt/tutorial',
        ],
      );
      expect(
        catalog.extraFolders.map((StoryFolder folder) => folder.title).toList(),
        <String>[
          'Act1autochess',
          'Guides',
          'Roguelike',
          'Sandbox',
          'Tutorials',
        ],
      );
    });

    test('sorts parts inside every folder by name', () {
      expect(
        catalog.extraFolders
            .firstWhere((StoryFolder folder) => folder.key == 'obt/guide')
            .parts
            .map((StoryPart part) => part.name),
        <String>[
          'obt/guide/advanced',
          'obt/guide/collision',
          'obt/guide/intro',
          'obt/guide/intro_upper',
        ],
      );
      expect(
        catalog.extraFolders
            .firstWhere((StoryFolder folder) => folder.key == 'obt/tutorial')
            .parts
            .map((StoryPart part) => part.name),
        <String>['obt/tutorial/tut_01', 'obt/tutorial/tut_02'],
      );
    });

    test('skips disabled extras', () {
      expect(catalog.partById.containsKey('disabled_guide'), isFalse);
      final Iterable<StoryPart> extras =
          catalog.extraFolders.expand((StoryFolder folder) => folder.parts);
      expect(
        extras.any(
          (StoryPart part) =>
              part.storyTxt == 'obt/guide/disabled_guide' ||
              part.storyTxt == 'obt/guide/also_disabled',
        ),
        isFalse,
      );
    });

    test('excludes curated scripts case-insensitively', () {
      expect(
        catalog.partById.containsKey('curated_lowercase_should_be_skipped'),
        isFalse,
      );
      final Iterable<StoryPart> extras =
          catalog.extraFolders.expand((StoryFolder folder) => folder.parts);
      expect(
        extras.any(
          (StoryPart part) => part.storyTxt == 'obt/main/level_main_02-01_beg',
        ),
        isFalse,
      );
    });

    test('deduplicates extras case-insensitively', () {
      final List<StoryPart> matches = catalog.extraFolders
          .expand((StoryFolder folder) => folder.parts)
          .where(
            (StoryPart part) =>
                part.storyTxt.toLowerCase() == 'obt/guide/intro_upper',
          )
          .toList();
      expect(matches.length, 1);
      expect(matches.single.id, 'guide_upper');
      expect(catalog.partById.containsKey('guide_upper_duplicate'), isFalse);
    });

    test('normalizes paths and falls back to the storyTxt for id and name', () {
      final StoryPart tutorial = catalog.partById['tut_02']!;
      expect(tutorial.storyTxt, 'obt/tutorial/tut_02');
      expect(tutorial.isExtra, isTrue);

      final StoryPart roguelike = catalog.partById['run_01']!;
      expect(roguelike.storyTxt, 'obt/roguelike/run_01');

      final StoryPart sandbox = catalog.partById['obt/sandboxperm/sandbox_01']!;
      expect(sandbox.name, 'obt/sandboxperm/sandbox_01');
      expect(sandbox.code, '');
      expect(sandbox.tag, '');

      final StoryPart chess = catalog.partById['autochess_01']!;
      expect(chess.storyTxt, 'activities/act1autochess/stage_01');
    });

    test('does not let extra ids shadow curated parts', () {
      final StoryPart part = catalog.partById['main_10_0']!;
      expect(part.isExtra, isFalse);
      expect(part.name, 'Part A');
    });

    test('counts only folder extras and keeps the curated map intact', () {
      expect(catalog.extraPartCount, 9);
      expect(catalog.partById.length, 20);
    });

    test('renames an extra whose id collides with a curated part', () {
      final StoryPart collision = catalog.extraFolders
          .expand((StoryFolder folder) => folder.parts)
          .firstWhere(
            (StoryPart part) => part.storyTxt == 'obt/guide/collision',
          );
      expect(collision.id, isNot('main_10_0'));
      expect(catalog.partById[collision.id]!.isExtra, isTrue);
      expect(catalog.partById['main_10_0']!.isExtra, isFalse);
    });
  });

  group('parseStoryCatalog input validation', () {
    test('requires both inputs', () {
      expect(
        () => parseStoryCatalog(<String>[]),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => parseStoryCatalog(<String>['{}']),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects non-map JSON documents', () {
      expect(
        () => parseStoryCatalog(<String>['[]', '{}']),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => parseStoryCatalog(<String>['{}', '[]']),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects invalid JSON', () {
      expect(
        () => parseStoryCatalog(<String>['{', '{}']),
        throwsA(isA<FormatException>()),
      );
    });

    test('returns an empty catalog for empty documents', () {
      final StoryCatalog empty = parseStoryCatalog(<String>['{}', '{}']);
      expect(empty.curated, isEmpty);
      expect(empty.extraFolders, isEmpty);
      expect(empty.partById, isEmpty);
      expect(empty.groupById, isEmpty);
    });
  });
}
