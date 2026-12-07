import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/models/stories/story_progress.dart';

void main() {
  group('StoryProgress.fromJson', () {
    test('round-trips through toJson', () {
      final StoryProgress progress = StoryProgress(
        line: 3,
        total: 10,
        updatedAt: DateTime.utc(2026, 12, 5, 10, 30, 15),
        completed: false,
      );
      final StoryProgress? parsed = StoryProgress.fromJson(progress.toJson());
      expect(parsed, isNotNull);
      expect(parsed!.line, 3);
      expect(parsed.total, 10);
      expect(parsed.updatedAt, DateTime.utc(2026, 12, 5, 10, 30, 15));
      expect(parsed.completed, isFalse);
    });

    test('parses JSON-decoded maps', () {
      final StoryProgress? parsed = StoryProgress.fromJson(
        jsonDecode(
          '{"line":4,"total":8,'
          '"updatedAt":"2026-12-05T10:30:15.000Z","completed":true}',
        ),
      );
      expect(parsed, isNotNull);
      expect(parsed!.line, 4);
      expect(parsed.total, 8);
      expect(parsed.completed, isTrue);
      expect(parsed.updatedAt, DateTime.utc(2026, 12, 5, 10, 30, 15));
    });

    test('clamps a line past the end to the last index', () {
      final StoryProgress progress = StoryProgress.fromJson(
        <String, dynamic>{'line': 42, 'total': 10, 'completed': false},
      )!;
      expect(progress.line, 9);
      expect(progress.total, 10);
    });

    test('clamps a negative line to zero', () {
      final StoryProgress progress = StoryProgress.fromJson(
        <String, dynamic>{'line': -5, 'total': 10},
      )!;
      expect(progress.line, 0);
    });

    test('uses line zero when the stored total is zero', () {
      final StoryProgress progress = StoryProgress.fromJson(
        <String, dynamic>{'line': 5, 'total': 0},
      )!;
      expect(progress.line, 0);
      expect(progress.total, 0);
    });

    test('preserves completed when true', () {
      final StoryProgress progress = StoryProgress.fromJson(
        <String, dynamic>{'line': 9, 'total': 10, 'completed': true},
      )!;
      expect(progress.completed, isTrue);
    });

    test('defaults completed to false when it is not a bool', () {
      final StoryProgress progress = StoryProgress.fromJson(
        <String, dynamic>{'line': 1, 'total': 10, 'completed': 'yes'},
      )!;
      expect(progress.completed, isFalse);
    });

    test('falls back to now for an invalid updatedAt', () {
      final StoryProgress progress = StoryProgress.fromJson(
        <String, dynamic>{
          'line': 1,
          'total': 10,
          'updatedAt': 'not-a-date',
        },
      )!;
      expect(progress.updatedAt.isUtc, isTrue);
    });

    test('rejects corrupt payloads', () {
      expect(StoryProgress.fromJson(null), isNull);
      expect(StoryProgress.fromJson('progress'), isNull);
      expect(StoryProgress.fromJson(<Object>[]), isNull);
      expect(StoryProgress.fromJson(<String, dynamic>{}), isNull);
      expect(
        StoryProgress.fromJson(
          <String, dynamic>{'line': '1', 'total': 10},
        ),
        isNull,
      );
      expect(
        StoryProgress.fromJson(
          <String, dynamic>{'line': 1, 'total': '10'},
        ),
        isNull,
      );
      expect(
        StoryProgress.fromJson(
          <String, dynamic>{'line': 1, 'total': 10.5},
        ),
        isNull,
      );
      expect(
        StoryProgress.fromJson(
          <String, dynamic>{'line': 1, 'total': -1},
        ),
        isNull,
      );
      expect(
        StoryProgress.fromJson(<String, dynamic>{'total': 10}),
        isNull,
      );
      expect(
        StoryProgress.fromJson(<String, dynamic>{'line': 1}),
        isNull,
      );
    });
  });
}
