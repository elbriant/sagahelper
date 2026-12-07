import 'package:flutter/material.dart';
import 'package:sagahelper/components/stories/story_asset_image.dart';
import 'package:sagahelper/core/stories/story_asset_source.dart';
import 'package:sagahelper/models/stories/story_script.dart';

class StorySpriteLayer extends StatelessWidget {
  const StorySpriteLayer({super.key, required this.line});

  final StoryLine line;

  @override
  Widget build(BuildContext context) {
    if (line.spriteNames.isEmpty) return const SizedBox.shrink();

    final List<String> sprites = line.spriteNames.take(3).toList();
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool wide = constraints.maxWidth > constraints.maxHeight * 1.1;
        if (sprites.length == 1) {
          return _sprite(
            sprites.first,
            alignment: Alignment.bottomCenter,
            speaking: _isSpeaking(sprites.first),
            wide: wide,
            slots: 1,
          );
        }
        final List<Alignment> alignments = switch (sprites.length) {
          2 => <Alignment>[Alignment.bottomLeft, Alignment.bottomRight],
          _ => <Alignment>[
              Alignment.bottomLeft,
              Alignment.bottomCenter,
              Alignment.bottomRight,
            ],
        };
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            for (int i = 0; i < sprites.length; i++)
              _sprite(
                sprites[i],
                alignment: alignments[i],
                speaking: _isSpeaking(sprites[i]) || line.focus == i + 1,
                wide: wide,
                slots: sprites.length,
              ),
          ],
        );
      },
    );
  }

  Widget _sprite(
    String name, {
    required Alignment alignment,
    required bool speaking,
    required bool wide,
    required int slots,
  }) {
    final double widthFactor = wide
        ? switch (slots) {
            1 => 0.7,
            2 => 0.5,
            _ => 0.38,
          }
        : switch (slots) {
            1 => 0.9,
            2 => 0.58,
            _ => 0.48,
          };
    return Align(
      alignment: alignment,
      child: FractionallySizedBox(
        widthFactor: widthFactor,
        heightFactor: wide ? 0.8 : 0.92,
        child: ClipRect(
          child: AnimatedOpacity(
            opacity: speaking || slots == 1 ? 1.0 : 0.55,
            duration: const Duration(milliseconds: 180),
            child: StoryAssetImage(
              urls: storySpriteCandidates(name),
              cacheName: 'sprite',
              fit: wide ? BoxFit.contain : BoxFit.cover,
              cacheWidth: 720,
              alignment: Alignment.bottomCenter,
            ),
          ),
        ),
      ),
    );
  }

  bool _isSpeaking(String spriteName) {
    final String speaker = line.speaker ?? '';
    if (speaker.isEmpty) return false;
    return _normalize(speaker) == _normalize(spriteName) ||
        _normalize(spriteName).contains(_normalize(speaker));
  }

  String _normalize(String value) =>
      value.split('#').first.split('@').first.split(r'$').first.toLowerCase();
}
