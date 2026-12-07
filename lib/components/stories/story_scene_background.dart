import 'package:flutter/material.dart';
import 'package:sagahelper/components/stories/story_asset_image.dart';
import 'package:sagahelper/core/stories/story_asset_source.dart';
import 'package:sagahelper/models/stories/story_script.dart';

class StorySceneBackground extends StatelessWidget {
  const StorySceneBackground({super.key, required this.line});

  final StoryLine line;

  @override
  Widget build(BuildContext context) {
    final String? image = line.cg ?? line.background;
    final String? background = line.background;
    if (image == null) {
      return const _NeutralBackground();
    }
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        StoryAssetImage(
          urls: <String>[
            if (line.cg != null) ...storyImageCandidates(image),
            if (background != null) ...storyBackgroundCandidates(background),
          ],
          cacheName: line.cg != null ? 'cg' : 'bg',
          fit: BoxFit.cover,
          cacheWidth: 1280,
          fallback: const _NeutralBackground(),
        ),
        const ColoredBox(color: Color(0x33000000)),
      ],
    );
  }
}

class _NeutralBackground extends StatelessWidget {
  const _NeutralBackground();

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            colors.surfaceContainerLow,
            colors.surfaceContainerHighest,
          ],
        ),
      ),
    );
  }
}
