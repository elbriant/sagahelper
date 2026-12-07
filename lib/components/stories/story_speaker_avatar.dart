import 'package:flutter/material.dart';
import 'package:sagahelper/components/stories/story_asset_image.dart';
import 'package:sagahelper/core/global_data.dart';
import 'package:sagahelper/core/stories/story_asset_source.dart';
import 'package:sagahelper/models/stories/story_script.dart';

class StorySpeakerAvatar extends StatelessWidget {
  const StorySpeakerAvatar({super.key, required this.line, this.size = 30.0});

  final StoryLine line;
  final double size;

  @override
  Widget build(BuildContext context) {
    final String? speaker = line.speaker;
    if (speaker == null || speaker.trim().isEmpty) {
      return const SizedBox.shrink();
    }
    final String? sprite = _speakerSprite();
    if (sprite == null) {
      return _GenericAvatar(size: size);
    }

    final String? charId = _charIdFromSprite(sprite);
    final Widget spriteFallback = _SpriteAvatar(sprite: sprite, size: size);
    if (charId == null) return spriteFallback;

    return ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            spriteFallback,
            StoryAssetImage(
              urls: <String>[operatorAvatarUrl(charId)],
              cacheName: 'speaker_avatar',
              fit: BoxFit.cover,
              cacheWidth: 160,
              fallback: const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }

  String? _speakerSprite() {
    if (line.spriteNames.isEmpty) return null;
    final String speaker = _normalize(line.speaker ?? '');
    if (speaker.isNotEmpty) {
      for (final String sprite in line.spriteNames) {
        final String normalized = _normalize(sprite);
        if (normalized.contains(speaker) || speaker.contains(normalized)) {
          return sprite;
        }
      }
    }
    final int? focus = line.focus;
    if (focus != null && focus > 0 && focus <= line.spriteNames.length) {
      return line.spriteNames[focus - 1];
    }
    for (final String sprite in line.spriteNames) {
      if (sprite.startsWith('char_')) return sprite;
    }
    return line.spriteNames.length == 1 ? line.spriteNames.first : null;
  }

  String? _charIdFromSprite(String sprite) {
    if (!sprite.startsWith('char_')) return null;
    final String withoutExpression = sprite.split('#').first.split(r'$').first;
    final RegExpMatch? match = RegExp(
      r'^(char_\d+_[A-Za-z0-9]+?)(?:_\d+)?$',
    ).firstMatch(withoutExpression);
    return match?.group(1);
  }

  String _normalize(String value) =>
      value.split('#').first.split('@').first.split(r'$').first.toLowerCase();
}

class _SpriteAvatar extends StatelessWidget {
  const _SpriteAvatar({required this.sprite, required this.size});

  final String sprite;
  final double size;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final double zoom = size * 2.4;
    return ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: ClipRect(
          child: OverflowBox(
            maxWidth: zoom,
            maxHeight: zoom,
            alignment: Alignment.topCenter,
            child: StoryAssetImage(
              urls: storySpriteCandidates(sprite),
              cacheName: 'speaker_sprite',
              width: zoom,
              height: zoom,
              fit: BoxFit.contain,
              alignment: Alignment.topCenter,
              cacheWidth: 280,
              fallback: Icon(
                Icons.person_outline,
                size: size * 0.6,
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GenericAvatar extends StatelessWidget {
  const _GenericAvatar({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: ColoredBox(
          color: colors.surfaceContainerHighest,
          child: Center(
            child: Icon(
              Icons.person_outline,
              size: size * 0.6,
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}
