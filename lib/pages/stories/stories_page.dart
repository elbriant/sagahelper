import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sagahelper/components/saga_busy.dart';
import 'package:sagahelper/components/saga_empty.dart';
import 'package:sagahelper/components/saga_error.dart';
import 'package:sagahelper/components/skeleton/constrained_content.dart';
import 'package:sagahelper/components/stories/story_group_card.dart';
import 'package:sagahelper/components/stories/story_part_tile.dart';
import 'package:sagahelper/core/stories/story_routes.dart';
import 'package:sagahelper/models/stories/story_catalog.dart';
import 'package:sagahelper/providers/stories/story_catalog_provider.dart';
import 'package:sagahelper/utils/misc.dart';

enum _StoriesTab { curated, other }

class StoriesPage extends ConsumerStatefulWidget {
  const StoriesPage({super.key});

  @override
  ConsumerState<StoriesPage> createState() => _StoriesPageState();
}

class _StoriesPageState extends ConsumerState<StoriesPage> {
  final TextEditingController _searchController = TextEditingController();
  _StoriesTab _tab = _StoriesTab.curated;
  String _search = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _retry() {
    ref.invalidate(storyCatalogDownloadProvider);
    ref.invalidate(storyCatalogProvider);
  }

  void _openGroup(StoryGroup group) {
    context.push(storyGroupRoute(group.id));
  }

  void _openPart(StoryPart part) {
    context.push(storyReaderRoute(part.id));
  }

  void _openExtraFolder(StoryFolder folder) {
    context.push(storyFolderRoute(folder.key));
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<StoryCatalog> catalogAsync =
        ref.watch(storyCatalogProvider);
    final AsyncValue<bool> downloadAsync =
        ref.watch(storyCatalogDownloadProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Stories'),
        leading: IconButton(
          onPressed: () => goBackOr(context, '/extra'),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: catalogAsync.when(
        loading: () {
          if (downloadAsync.isLoading || !downloadAsync.hasValue) {
            return const SagaBusy(message: 'Preparing stories...');
          }
          return const SagaBusy(message: 'Reading story catalog...');
        },
        error: (Object error, StackTrace stackTrace) => SagaError(
          error: error,
          onRetry: _retry,
        ),
        data: (StoryCatalog catalog) => _buildCatalog(catalog),
      ),
    );
  }

  Widget _buildCatalog(StoryCatalog catalog) {
    final List<StoryGroup> curated = catalog.curated;
    final String needle = _search.trim().toLowerCase();

    return ConstrainedContent(
      maxWidth: 1100,
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16.0, 12.0, 16.0, 8.0),
            child: Column(
              children: <Widget>[
                TextField(
                  controller: _searchController,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Search stories...',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (String value) => setState(() => _search = value),
                ),
                const SizedBox(height: 10.0),
                SegmentedButton<_StoriesTab>(
                  segments: const <ButtonSegment<_StoriesTab>>[
                    ButtonSegment<_StoriesTab>(
                      value: _StoriesTab.curated,
                      label: Text('Curated'),
                    ),
                    ButtonSegment<_StoriesTab>(
                      value: _StoriesTab.other,
                      label: Text('Other scripts'),
                    ),
                  ],
                  selected: <_StoriesTab>{_tab},
                  onSelectionChanged: (Set<_StoriesTab> value) {
                    setState(() => _tab = value.first);
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: _tab == _StoriesTab.curated
                ? _buildCurated(curated, needle)
                : _buildOther(catalog, needle),
          ),
        ],
      ),
    );
  }

  Widget _buildCurated(List<StoryGroup> curated, String needle) {
    if (needle.isNotEmpty) {
      final List<StoryPart> matches = <StoryPart>[];
      for (final StoryGroup group in curated) {
        final bool groupMatches = group.title.toLowerCase().contains(needle);
        for (final StoryPart part in group.parts) {
          if (groupMatches ||
              part.name.toLowerCase().contains(needle) ||
              part.code.toLowerCase().contains(needle) ||
              part.tag.toLowerCase().contains(needle)) {
            matches.add(part);
          }
        }
      }
      if (matches.isEmpty) {
        return const SagaEmpty(message: 'No stories found');
      }
      return ListView.builder(
        padding: const EdgeInsets.fromLTRB(8.0, 0, 8.0, 24.0),
        itemCount: matches.length,
        itemBuilder: (BuildContext context, int index) {
          final StoryPart part = matches[index];
          final StoryGroup? group = _groupOf(curated, part.groupId);
          return StoryPartTile(
            part: part,
            subtitle: <String>[
              if (group != null) group.title,
              if (part.subtitle.isNotEmpty) part.subtitle,
            ].join(' · '),
            onTap: () => _openPart(part),
          );
        },
      );
    }

    if (curated.isEmpty) {
      return const SagaEmpty(message: 'No stories found');
    }

    final List<Widget> slivers = <Widget>[];
    for (final StoryGroupKind kind in <StoryGroupKind>[
      StoryGroupKind.mainline,
      StoryGroupKind.activity,
      StoryGroupKind.miniActivity,
      StoryGroupKind.operatorRecord,
    ]) {
      final List<StoryGroup> groups =
          curated.where((StoryGroup group) => group.kind == kind).toList();
      if (groups.isEmpty) continue;
      slivers.add(
        SliverToBoxAdapter(
          child: _SectionTitle(
            title: _kindTitle(kind),
            count: groups.length,
          ),
        ),
      );
      slivers.add(
        SliverList.builder(
          itemCount: groups.length,
          itemBuilder: (BuildContext context, int index) {
            final StoryGroup group = groups[index];
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0),
              child: StoryGroupCard(
                group: group,
                cardIndex: index + kind.index * 3,
                onTap: () => _openGroup(group),
              ),
            );
          },
        ),
      );
    }

    return CustomScrollView(
      slivers: <Widget>[
        ...slivers,
        const SliverToBoxAdapter(child: SizedBox(height: 24.0)),
      ],
    );
  }

  Widget _buildOther(StoryCatalog catalog, String needle) {
    if (needle.isNotEmpty) {
      final List<StoryPart> matches = <StoryPart>[];
      for (final StoryFolder folder in catalog.extraFolders) {
        final bool folderMatches = folder.title.toLowerCase().contains(needle);
        for (final StoryPart part in folder.parts) {
          if (folderMatches || part.name.toLowerCase().contains(needle)) {
            matches.add(part);
          }
        }
      }
      if (matches.isEmpty) return const SagaEmpty(message: 'No scripts found');
      return ListView.builder(
        padding: const EdgeInsets.fromLTRB(8.0, 0, 8.0, 24.0),
        itemCount: matches.length,
        itemBuilder: (BuildContext context, int index) {
          final StoryPart part = matches[index];
          return StoryPartTile(
            part: part,
            subtitle: part.storyTxt,
            onTap: () => _openPart(part),
          );
        },
      );
    }

    if (catalog.extraFolders.isEmpty) {
      return const SagaEmpty(message: 'No extra scripts found');
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(8.0, 0, 8.0, 24.0),
      itemCount: catalog.extraFolders.length + 1,
      itemBuilder: (BuildContext context, int index) {
        if (index == 0) {
          return const Card(
            margin: EdgeInsets.fromLTRB(8.0, 4.0, 8.0, 10.0),
            child: Padding(
              padding: EdgeInsets.all(12.0),
              child: Text(
                'Internal/game scripts. Some may be incomplete or out of context.',
              ),
            ),
          );
        }
        final StoryFolder folder = catalog.extraFolders[index - 1];
        return ListTile(
          leading: const Icon(Icons.folder_outlined),
          title: Text(folder.title),
          subtitle: Text('${folder.parts.length} scripts'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _openExtraFolder(folder),
        );
      },
    );
  }

  StoryGroup? _groupOf(List<StoryGroup> groups, String id) {
    for (final StoryGroup group in groups) {
      if (group.id == id) return group;
    }
    return null;
  }

  String _kindTitle(StoryGroupKind kind) => switch (kind) {
        StoryGroupKind.mainline => 'Main Story',
        StoryGroupKind.activity => 'Events',
        StoryGroupKind.miniActivity => 'Mini Events',
        StoryGroupKind.operatorRecord => 'Operator Records',
        StoryGroupKind.extra => 'Other',
      };
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 6.0),
      child: Row(
        children: <Widget>[
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(width: 8.0),
          Text(
            '$count',
            style: TextStyle(color: Theme.of(context).colorScheme.outline),
          ),
        ],
      ),
    );
  }
}
