import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sagahelper/components/saga_busy.dart';
import 'package:sagahelper/components/saga_empty.dart';
import 'package:sagahelper/components/saga_error.dart';
import 'package:sagahelper/components/skeleton/constrained_content.dart';
import 'package:sagahelper/components/stories/story_part_tile.dart';
import 'package:sagahelper/core/stories/story_routes.dart';
import 'package:sagahelper/models/stories/story_catalog.dart';
import 'package:sagahelper/providers/stories/story_catalog_provider.dart';
import 'package:sagahelper/utils/misc.dart';

class StoryGroupPage extends ConsumerWidget {
  const StoryGroupPage({super.key, required this.groupId});

  final String groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<StoryCatalog> catalogAsync =
        ref.watch(storyCatalogProvider);
    return catalogAsync.when(
      loading: () => const Scaffold(body: SagaBusy()),
      error: (Object error, StackTrace stackTrace) => Scaffold(
        appBar: AppBar(),
        body: SagaError(
          error: error,
          onRetry: () {
            ref.invalidate(storyCatalogDownloadProvider);
            ref.invalidate(storyCatalogProvider);
          },
        ),
      ),
      data: (StoryCatalog catalog) {
        final StoryGroup? group = catalog.groupById[groupId];
        if (group == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const SagaEmpty(message: 'Story group not found'),
          );
        }
        return Scaffold(
          appBar: AppBar(
            title: Text(group.title),
            leading: IconButton(
              onPressed: () => goBackOr(context, kStoriesRoute),
              icon: const Icon(Icons.arrow_back),
            ),
          ),
          body: ConstrainedContent(
            maxWidth: 900,
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(8.0, 8.0, 8.0, 24.0),
              itemCount: group.parts.length,
              itemBuilder: (BuildContext context, int index) {
                final StoryPart part = group.parts[index];
                return StoryPartTile(
                  part: part,
                  subtitle: part.subtitle,
                  onTap: () => context.push(storyReaderRoute(part.id)),
                );
              },
            ),
          ),
        );
      },
    );
  }
}
