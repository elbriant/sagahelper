import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/core/stories/story_asset_source.dart';

void main() {
  test('maps playable character sprites', () {
    expect(
      storySpriteCandidates('char_220_grani#5').first,
      endsWith('/char_220_grani_5.png'),
    );
    expect(
      storySpriteCandidates('char_002_amiya_1#5'),
      contains(endsWith('/char_002_amiya_5.png')),
    );
    expect(
      storySpriteCandidates('char_102_texas_1#4'),
      contains(endsWith('/char_102_texas_4.png')),
    );
  });

  test('maps custom avg sprites with \$1 and omitted _1', () {
    expect(
      storySpriteCandidates('avg_npc_523_1#1\$1'),
      contains(endsWith('/avg_npc_523_1%241.png')),
    );
    expect(
      storySpriteCandidates('avg_npc_693_1#4\$1'),
      contains(endsWith('/avg_npc_693_1_4%241.png')),
    );
    expect(
      storySpriteCandidates('avg_103_angel_1#1\$1'),
      contains(endsWith('/avg_103_angel_1%241.png')),
    );
  });

  test('maps plain NPC sprites', () {
    expect(
      storySpriteCandidates('avg_npc_009').first,
      endsWith('/avg_npc_009.png'),
    );
  });

  test('builds background and image URLs', () {
    expect(
      storyBackgroundCandidates('bg_med').first,
      endsWith('/avg/backgrounds/bg_med.png'),
    );
    expect(
      storyImageCandidates('ac1_0').first,
      endsWith('/avg/images/ac1_0.png'),
    );
    expect(
      storyImageCandidates('cgitem_44_i04').first,
      endsWith('/avg/items/cgitem_44_i04.png'),
    );
    expect(
      storyImageCandidates('ac1_0'),
      contains(endsWith('/avg/items/ac1_0.png')),
    );
  });

  test('recognizes placeholder backgrounds', () {
    expect(isStoryPlaceholderImage('bg_black'), isTrue);
    expect(isStoryPlaceholderImage('bg_night_white'), isTrue);
    expect(isStoryPlaceholderImage('bg_wild_m'), isFalse);
  });
}
