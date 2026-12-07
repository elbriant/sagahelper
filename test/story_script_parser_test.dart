import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/core/stories/story_script_parser.dart';
import 'package:sagahelper/models/stories/story_script.dart';

import 'fixtures/story/fixtures.dart';

void main() {
  late StoryScript script;

  setUpAll(() {
    script = parseStoryScript(readStoryFixture('script_dialogue.txt'));
  });

  group('parseStoryScript dialogue', () {
    test('reads the header title and sanitizes it', () {
      expect(script.headerTitle, 'Demo & Title');
    });

    test('parses a speaker line and keeps a scene snapshot', () {
      final StoryLine line = script.lines[0];
      expect(line.speaker, 'Bounty Hunter');
      expect(line.text, 'Hah, what a trooper...');
      expect(
        line.spriteNames,
        <String>['avg_npc_009', 'char_220_grani#5'],
      );
      expect(line.background, 'bg_med');
      expect(line.cg, isNull);
      expect(line.focus, 1);
      expect(line.isNarration, isFalse);
      expect(line.isSubtitle, isFalse);
      expect(line.isChoice, isFalse);
      expect(line.hasVisualScene, isTrue);
    });

    test('keeps earlier snapshots when later commands change the scene', () {
      expect(script.lines[0].spriteNames.length, 2);
      expect(script.lines[0].background, 'bg_med');
      expect(
        script.lines[1].spriteNames,
        <String>['char_220_grani#5'],
      );
      expect(script.lines[1].focus, isNull);
      expect(script.lines[4].spriteNames, isEmpty);
      expect(script.lines[4].background, isNull);
      expect(script.lines[4].cg, isNull);
    });

    test('parses subtitles with the current scene', () {
      final StoryLine line = script.lines[2];
      expect(line.speaker, isNull);
      expect(line.text, '...');
      expect(line.isNarration, isTrue);
      expect(line.isSubtitle, isTrue);
      expect(line.spriteNames, <String>['char_220_grani#5']);
      expect(line.background, 'bg_med');
      expect(line.cg, 'ac1_0');
      expect(line.focus, isNull);
    });

    test('sanitizes inline markup and entities', () {
      expect(
        script.lines[1].text,
        '—Shh! Everyone, quiet & still!',
      );
    });

    test('parses decisions as non-interactive choices', () {
      final StoryLine line = script.lines[3];
      expect(line.speaker, isNull);
      expect(line.text, '');
      expect(line.choices, <String>['Stay', 'Go', 'Hide']);
      expect(line.isChoice, isTrue);
      expect(line.isNarration, isFalse);
      expect(line.isSubtitle, isFalse);
    });

    test('treats bare lines as narration', () {
      final StoryLine line = script.lines[4];
      expect(line.speaker, isNull);
      expect(line.text, 'A lone narration line.');
      expect(line.isNarration, isTrue);
      expect(line.isSubtitle, isFalse);
      expect(line.hasVisualScene, isFalse);
    });

    test('parses multiline dialogue', () {
      final StoryLine line = script.lines[5];
      expect(line.speaker, 'Amiya');
      expect(line.text, 'Multiline text.');
      expect(line.isNarration, isFalse);
      expect(line.isSubtitle, isFalse);
    });

    test('does not create lines for known or unknown commands', () {
      expect(script.lines.length, 6);
      expect(
        script.lines.any(
          (StoryLine line) => line.text.contains('unknowncommand'),
        ),
        isFalse,
      );
    });
  });

  group('parseStoryScript commands', () {
    test('accepts lower-case and upper-case command names', () {
      final StoryScript parsed = parseStoryScript(
        '[character(name="a",name2="b")]\n'
        '[background(image="bg_x")]\n'
        '[IMAGE(image="cg_x")]\n'
        '[dialog]\n'
        '[NAME="speaker"] hello\n',
      );
      final StoryLine line = parsed.lines.single;
      expect(line.speaker, 'speaker');
      expect(line.text, 'hello');
      expect(line.spriteNames, <String>['a', 'b']);
      expect(line.background, 'bg_x');
      expect(line.cg, 'cg_x');
    });

    test('clears sprites with a bare Character command', () {
      final StoryScript parsed = parseStoryScript(
        '[Character(name="a")]\n'
        '[Character]\n'
        '[name="a"] after\n',
      );
      expect(parsed.lines.single.spriteNames, isEmpty);
      expect(parsed.lines.single.focus, isNull);
    });

    test('tracks modern charslot commands and focus slots', () {
      final StoryScript parsed = parseStoryScript(
        '[charslot(slot="l", name="avg_npc_004")]\n'
        '[charslot(slot="r", name="avg_npc_093#2", focus="r")]\n'
        '[name="Happy Peasant Woman"] hi\n'
        '[charslot(slot="m", name="avg_npc_1968_1#1\$1")]\n'
        '[name="Talulah"] hello\n'
        '[charslot]\n'
        '[name="Talulah"] alone\n',
      );
      expect(
        parsed.lines[0].spriteNames,
        <String>['avg_npc_004', 'avg_npc_093#2'],
      );
      expect(parsed.lines[0].focus, 3);
      expect(
        parsed.lines[1].spriteNames,
        <String>['avg_npc_004', 'avg_npc_1968_1#1\$1', 'avg_npc_093#2'],
      );
      expect(parsed.lines[1].focus, 2);
      expect(parsed.lines[2].spriteNames, isEmpty);
      expect(parsed.lines[2].focus, isNull);
    });

    test('ignores unknown commands without throwing', () {
      final StoryScript parsed = parseStoryScript(
        '[Bogus(foo="bar")]\n'
        '[PlaySound(key="x")]\n'
        '[CameraShake(duration=0.5)]\n'
        '[name="X"] kept\n',
      );
      expect(parsed.lines.length, 1);
      expect(parsed.lines.single.text, 'kept');
    });

    test('sanitizes bare narration lines', () {
      final StoryScript parsed = parseStoryScript(
        'A <i>quiet</i> line &amp; more\n',
      );
      expect(parsed.lines.single.text, 'A quiet line & more');
      expect(parsed.lines.single.isNarration, isTrue);
    });

    test('reads the unquoted focus attribute used by gamedata', () {
      final StoryScript parsed = parseStoryScript(
        '[Character(name="a",name2="b",focus=1)]\n'
        '[name="a"] hi\n',
      );
      expect(parsed.lines.single.focus, 1);
    });
  });

  group('parseStoryScript input handling', () {
    test('returns an empty script for an empty fixture', () {
      final StoryScript parsed =
          parseStoryScript(readStoryFixture('script_empty.txt'));
      expect(parsed.lines, isEmpty);
      expect(parsed.headerTitle, isNull);
    });

    test('returns an empty script for a zero-length string', () {
      final StoryScript parsed = parseStoryScript('');
      expect(parsed.lines, isEmpty);
      expect(parsed.headerTitle, isNull);
    });

    test('tolerates a BOM and CRLF line endings', () {
      final StoryScript parsed = parseStoryScript(
        '\uFEFF[dialog]\r\n[name="X"] hi\r\n',
      );
      expect(parsed.lines.single.speaker, 'X');
      expect(parsed.lines.single.text, 'hi');
    });

    test('rejects scripts larger than the safety limit', () {
      final String huge = List<String>.filled(2 * 1024 * 1024 + 1, 'a').join();
      expect(
        () => parseStoryScript(huge),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
