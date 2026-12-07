import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/core/stories/story_cover_parser.dart';
import 'package:sagahelper/models/stories/story_cover.dart';

void main() {
  test('collects real CGs and backgrounds from a pure visual script', () {
    final StoryCover cover = parseStoryCover(
      <String>[
        '\uFEFF[HEADER(key="title_test")]',
        '[Background(image="bg_wild_m", fadetime=1)]',
        '[Image(image="avg_6_1", fadetime=0)]',
        '[Image]',
        '[name="Amiya"]   Doctor.',
        '[Image(image="avg_6_2")]',
        '[Background(image="bg_black")]',
        '',
      ].join('\r\n'),
    );

    expect(cover.cgs, <String>['avg_6_1', 'avg_6_2']);
    expect(cover.backgrounds, <String>['bg_wild_m']);
  });

  test('keeps command order and removes duplicates', () {
    final StoryCover cover = parseStoryCover(
      <String>[
        '[Background(image="bg_med")]',
        '[Image(image="ac1_0")]',
        '[Image(image="ac1_0")]',
        '[Background(image="bg_med")]',
        '[IMAGE(image="071_mini01")]',
      ].join('\n'),
    );

    expect(cover.cgs, <String>['ac1_0', '071_mini01']);
    expect(cover.backgrounds, <String>['bg_med']);
  });

  test('ignores images without a value and placeholder names', () {
    final StoryCover cover = parseStoryCover(
      <String>[
        '[Image(fadetime=0)]',
        '[Image(image="")]',
        '[Background(image="bg_white")]',
        '[Background(image="bg_none")]',
      ].join('\n'),
    );

    expect(cover.isEmpty, isTrue);
  });

  test('rejects scripts larger than the parser limit', () {
    expect(
      () => parseStoryCover('a' * (2 * 1024 * 1024 + 1)),
      throwsFormatException,
    );
  });
}
