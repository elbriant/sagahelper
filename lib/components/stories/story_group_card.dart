import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/components/stories/story_asset_image.dart';
import 'package:sagahelper/core/stories/story_asset_source.dart';
import 'package:sagahelper/models/stories/story_catalog.dart';
import 'package:sagahelper/models/stories/story_cover.dart';
import 'package:sagahelper/providers/stories/story_cover_provider.dart';

class StoryGroupCard extends ConsumerStatefulWidget {
  const StoryGroupCard({
    super.key,
    required this.group,
    required this.onTap,
    this.cardIndex = 0,
  });

  final StoryGroup group;
  final VoidCallback onTap;
  final int cardIndex;

  @override
  ConsumerState<StoryGroupCard> createState() => _StoryGroupCardState();
}

class _StoryGroupCardState extends ConsumerState<StoryGroupCard>
    with SingleTickerProviderStateMixin {
  static const List<String> _fallbackArt = <String>[
    'assets/extra/stories/ambient_med.jpg',
    'assets/extra/stories/story_cg_amiya.jpg',
    'assets/extra/stories/ambient_lungmen.jpg',
    'assets/extra/stories/story_cg_kaltsit.jpg',
    'assets/extra/stories/ambient_county.jpg',
    'assets/extra/stories/story_cg_lungmen.jpg',
    'assets/extra/stories/ambient_waste.jpg',
    'assets/extra/stories/story_cg_rhodes.jpg',
  ];

  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 9),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final StoryGroup group = widget.group;
    final StoryPart? first = group.parts.isEmpty ? null : group.parts.first;
    final AsyncValue<StoryCover> coverAsync = first == null
        ? const AsyncValue<StoryCover>.data(StoryCover.empty)
        : ref.watch(storyCoverProvider(first.id));
    final StoryCover cover = coverAsync.asData?.value ?? StoryCover.empty;
    final List<String> coverUrls = _coverUrls(cover);
    final bool coverSettled = coverAsync.hasValue || coverAsync.hasError;
    final bool showFallbackArt = coverSettled && coverUrls.isEmpty;
    final ColorScheme colors = Theme.of(context).colorScheme;
    final IconData icon = switch (group.kind) {
      StoryGroupKind.mainline => Icons.auto_stories_outlined,
      StoryGroupKind.activity => Icons.celebration_outlined,
      StoryGroupKind.miniActivity => Icons.local_activity_outlined,
      StoryGroupKind.operatorRecord => Icons.record_voice_over_outlined,
      StoryGroupKind.extra => Icons.folder_outlined,
    };
    final Widget fallbackArtwork = Image.asset(
      _fallbackArt[widget.cardIndex % _fallbackArt.length],
      fit: BoxFit.cover,
      alignment: Alignment.center,
      filterQuality: FilterQuality.medium,
    );

    return Card(
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 5.0),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18.0),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.55)),
      ),
      clipBehavior: Clip.hardEdge,
      child: InkWell(
        onTap: widget.onTap,
        child: SizedBox(
          height: 152.0,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              ColoredBox(color: colors.surfaceContainer),
              ScaleTransition(
                scale: Tween<double>(begin: 1.0, end: 1.06).animate(
                  CurvedAnimation(
                    parent: _controller,
                    curve: Curves.easeInOutSine,
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    if (showFallbackArt)
                      fallbackArtwork
                    else
                      _StoryCoverSkeleton(icon: icon),
                    if (coverUrls.isNotEmpty)
                      StoryAssetImage(
                        urls: coverUrls,
                        cacheName: 'story_group_${group.id}',
                        fit: BoxFit.cover,
                        cacheWidth: 900,
                        fadeIn: true,
                        fallback: fallbackArtwork,
                      ),
                  ],
                ),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      Color(0x22000000),
                      Color(0x77000000),
                      Color(0xDD000000),
                    ],
                    stops: <double>[0.0, 0.55, 1.0],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14.0, 12.0, 10.0, 12.0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.42),
                              borderRadius: BorderRadius.circular(10.0),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(7.0),
                              child:
                                  Icon(icon, color: Colors.white, size: 20.0),
                            ),
                          ),
                          const SizedBox(height: 8.0),
                          Text(
                            group.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18.0,
                              fontWeight: FontWeight.w800,
                              shadows: <Shadow>[Shadow(blurRadius: 3.0)],
                            ),
                          ),
                          Text(
                            '${group.parts.length} ${group.parts.length == 1 ? 'part' : 'parts'}',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.78),
                              fontSize: 12.0,
                              shadows: const <Shadow>[Shadow(blurRadius: 2.0)],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: Colors.white),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<String> _coverUrls(StoryCover cover) {
    final List<String> urls = <String>[
      for (final String cg in _rotate(cover.cgs, 4))
        ...storyImageCandidates(cg),
      for (final String background in _rotate(cover.backgrounds, 3))
        ...storyBackgroundCandidates(background),
    ];
    return <String>{...urls}.take(8).toList(growable: false);
  }

  List<String> _rotate(List<String> values, int max) {
    if (values.isEmpty) return const <String>[];
    final int start = widget.cardIndex % values.length;
    return <String>[
      for (int i = 0; i < values.length && i < max; i++)
        values[(start + i) % values.length],
    ];
  }
}

class _StoryCoverSkeleton extends StatelessWidget {
  const _StoryCoverSkeleton({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            colors.surfaceContainerHigh,
            colors.surfaceContainerLow,
            colors.surfaceContainerHigh,
          ],
        ),
      ),
      child: Center(
        child: Icon(
          icon,
          size: 42.0,
          color: colors.onSurfaceVariant.withValues(alpha: 0.22),
        ),
      ),
    );
  }
}
