import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/core/stories/story_text_sanitizer.dart';

void main() {
  group('sanitizeStoryText', () {
    test('strips formatting tags', () {
      expect(
        sanitizeStoryText('<i>italic</i> <b>bold</b>'),
        'italic bold',
      );
    });

    test('strips tags with attributes', () {
      expect(
        sanitizeStoryText('<color=#ff0000>red</color>'),
        'red',
      );
    });

    test('decodes basic entities', () {
      expect(
        sanitizeStoryText('&amp; &lt; &gt; &quot; &#39;'),
        '& < > " \'',
      );
    });

    test('handles tags and entities together', () {
      expect(sanitizeStoryText('<i>A &amp; B</i>'), 'A & B');
    });

    test('preserves inner whitespace and line breaks', () {
      expect(
        sanitizeStoryText('  first\n second  '),
        'first\n second',
      );
    });

    test('returns empty text when only tags remain', () {
      expect(sanitizeStoryText('<i></i>'), '');
    });

    test('removes anchor markup but keeps its text', () {
      expect(
        sanitizeStoryText('<a href="https://example.com">link</a>'),
        'link',
      );
    });

    test('leaves unknown entities untouched', () {
      expect(sanitizeStoryText('&nbsp;'), '&nbsp;');
    });
  });
}
