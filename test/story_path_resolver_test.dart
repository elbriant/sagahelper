import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/core/stories/story_path_resolver.dart';

void main() {
  group('storyFileCandidates', () {
    test('tries the exact path first', () {
      expect(
        storyFileCandidates('obt/main/level_main_00-01'),
        <String>['/story/obt/main/level_main_00-01.txt'],
      );
    });

    test('uppercases a lower-case _beg suffix', () {
      expect(
        storyFileCandidates('obt/main/level_main_00-01_beg'),
        <String>[
          '/story/obt/main/level_main_00-01_beg.txt',
          '/story/obt/main/level_main_00-01_BEG.txt',
        ],
      );
    });

    test('uppercases a lower-case _end suffix', () {
      expect(
        storyFileCandidates('obt/main/level_main_00-01_end'),
        <String>[
          '/story/obt/main/level_main_00-01_end.txt',
          '/story/obt/main/level_main_00-01_END.txt',
        ],
      );
    });

    test('normalizes .txt and story/ prefixes to the same candidates', () {
      const List<String> expected = <String>[
        '/story/obt/main/level_main_00-01_beg.txt',
        '/story/obt/main/level_main_00-01_BEG.txt',
      ];
      expect(
        storyFileCandidates('obt/main/level_main_00-01_beg.txt'),
        expected,
      );
      expect(
        storyFileCandidates('story/obt/main/level_main_00-01_beg'),
        expected,
      );
      expect(
        storyFileCandidates('/story/obt/main/level_main_00-01_beg.txt'),
        expected,
      );
    });

    test('adds the fully lower-case path for mixed-case input', () {
      expect(
        storyFileCandidates('Obt/Main/Level_Main_00-01_Beg'),
        <String>[
          '/story/Obt/Main/Level_Main_00-01_Beg.txt',
          '/story/Obt/Main/Level_Main_00-01_BEG.txt',
          '/story/obt/main/level_main_00-01_beg.txt',
        ],
      );
    });

    test('keeps an already upper-case suffix as the first candidate', () {
      final List<String> candidates = storyFileCandidates(
        'obt/main/level_main_00-01_BEG',
      );
      expect(
        candidates.first,
        '/story/obt/main/level_main_00-01_BEG.txt',
      );
      expect(
        candidates,
        contains('/story/obt/main/level_main_00-01_beg.txt'),
      );
    });

    test('does not invent suffixes for plain names', () {
      expect(
        storyFileCandidates('obt/main/plain_name'),
        <String>['/story/obt/main/plain_name.txt'],
      );
    });

    test('returns no candidates for blank input', () {
      expect(storyFileCandidates(''), isEmpty);
      expect(storyFileCandidates('   '), isEmpty);
      expect(storyFileCandidates('/'), isEmpty);
      expect(storyFileCandidates('story/'), isEmpty);
    });

    test('reports unavailable stories with a domain exception', () {
      const StoryUnavailableException error =
          StoryUnavailableException('obt/main/missing');
      expect(error.toString(), 'Story not available: obt/main/missing');
    });
  });
}
