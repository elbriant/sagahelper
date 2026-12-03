import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sagahelper/components/entities/entity_filters_popup.dart';
import 'package:sagahelper/components/entities/entity_tile.dart';
import 'package:sagahelper/components/gamedata_status.dart';
import 'package:sagahelper/components/saga_busy.dart';
import 'package:sagahelper/components/saga_empty.dart';
import 'package:sagahelper/components/skeleton/grid_skeleton.dart';
import 'package:sagahelper/components/traslucent_ui.dart';
import 'package:sagahelper/components/image_fetch_grid.dart';
import 'package:sagahelper/core/operator_grid.dart';
import 'package:sagahelper/core/responsive.dart';
import 'package:sagahelper/models/entities/catalog_entry.dart';
import 'package:sagahelper/models/entities/catalog_options.dart';
import 'package:sagahelper/models/server_state.dart' show DataState;
import 'package:sagahelper/providers/config_provider.dart';
import 'package:sagahelper/providers/entity_catalog_provider.dart';
import 'package:sagahelper/providers/gamedata_recovery.dart';
import 'package:sagahelper/providers/image_fetch_registry.dart';
import 'package:sagahelper/providers/server_provider.dart';
import 'package:sagahelper/utils/misc.dart';

class EntitiesPage extends ConsumerStatefulWidget {
  const EntitiesPage({super.key});

  @override
  ConsumerState<EntitiesPage> createState() => _EntitiesPageState();
}

class _EntitiesPageState extends ConsumerState<EntitiesPage>
    with GamedataRetryState<EntitiesPage> {
  final TextEditingController _searchController = TextEditingController();

  bool _searching = false;
  String _search = '';
  CatalogSort _sort = CatalogSort.handbook;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<CatalogEntry> _filtered(List<CatalogEntry> entries) {
    final String needle = _search.trim().toLowerCase();
    final List<CatalogEntry> result = entries.where((CatalogEntry entry) {
      if (needle.isEmpty) return true;
      return entry.name.toLowerCase().contains(needle) ||
          entry.id.toLowerCase().contains(needle) ||
          (entry.enemyIndex?.toLowerCase().contains(needle) ?? false);
    }).toList();

    switch (_sort) {
      case CatalogSort.handbook:
        break;
      case CatalogSort.name:
        result.sort(
          (CatalogEntry a, CatalogEntry b) =>
              a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
      case CatalogSort.creation:
        result.sort((CatalogEntry a, CatalogEntry b) {
          final int kindOrder = a.kind.index.compareTo(b.kind.index);
          if (kindOrder != 0) return kindOrder;
          return _idNumber(a.id).compareTo(_idNumber(b.id));
        });
      case CatalogSort.rarity:
        result.sort((CatalogEntry a, CatalogEntry b) {
          final int rarityOrder = b.rarity.compareTo(a.rarity);
          if (rarityOrder != 0) return rarityOrder;
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
    }

    return result;
  }

  Future<void> _reloadCatalog(Object? error) {
    return retryGamedataFromPage(
      ref,
      flow: GamedataFlow.entities,
      error: error,
    );
  }

  /// Número del id (`char_002_amiya` → 2). Los ids sin número quedan al final.
  int _idNumber(String id) {
    final List<String> parts = id.split('_');
    for (final String part in parts) {
      final int? value = int.tryParse(part);
      if (value != null) return value;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final translucent =
        ref.watch(configProvider.select((p) => p.useTranslucentUi));
    final CatalogOptions options =
        ref.watch(configProvider.select((p) => p.entityViewerOptions));
    final catalogAsync = ref.watch(entityCatalogProvider);
    final downloadAsync = ref.watch(enemyHandbookDownloadProvider);
    // Mientras se descarga el gamedata los providers fallan: se espera en vez
    // de mostrar un error que se resolverá solo.
    final bool downloading = retryingGamedata ||
        ref.watch(currentServerStateProvider).state == DataState.downloading;

    // El catálogo necesita los operadores: si no hay gamedata, se pide.
    requestGamedataIfMissing(ref, catalogAsync.error);
    invalidateWhenGamedataSettles(
      ref,
      flows: const <GamedataFlow>{GamedataFlow.entities},
    );

    final Widget body = catalogAsync.when(
      data: (List<CatalogEntry> entries) {
        final List<CatalogEntry> filtered = _filtered(entries);
        if (filtered.isEmpty) {
          return const SagaEmpty(message: 'No entities found');
        }
        return _grid(filtered, options);
      },
      error: (Object error, StackTrace stack) => GamedataStatusView(
        isDownloading: downloading,
        downloadingMessage: 'Updating gamedata...',
        onRetry: () => _reloadCatalog(catalogAsync.error),
      ),
      // Descargando el gamedata principal ⇒ saga; montando el catálogo ya
      // descargado ⇒ shimmer que replica la geometría real del grid.
      loading: () {
        if (downloading) {
          return const GamedataStatusView(isDownloading: true);
        }
        if (downloadAsync.isLoading) {
          return const SagaBusy(message: 'Updating enemy data...');
        }
        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool compact = context.isCompact;
            return GridSkeleton(
              crossAxisCount: catalogColumns(
                compact: compact,
                availableWidth: constraints.maxWidth,
                pref: options.columns,
              ),
              childAspectRatio: 1.0,
              padding: context.gridPagePadding,
              mainAxisSpacing: context.gridSpacing,
              crossAxisSpacing: context.gridSpacing,
            );
          },
        );
      },
    );

    return Scaffold(
      extendBodyBehindAppBar: true,
      extendBody: true,
      bottomNavigationBar: const SystemNavBar(),
      appBar: AppBar(
        flexibleSpace: ConditionalTranslucentWidget(
          conditional: translucent,
          child: Container(
            color: translucent ? Colors.transparent : null,
          ),
        ),
        backgroundColor: Theme.of(context)
            .colorScheme
            .surfaceContainer
            .withValues(alpha: translucent ? 0.5 : 1),
        title: _searching
            ? TextField(
                autofocus: true,
                textAlignVertical: TextAlignVertical.center,
                controller: _searchController,
                decoration: InputDecoration(
                  prefixIcon: IconButton(
                    icon: const Icon(Icons.search_off),
                    onPressed: () {
                      _searchController.text = '';
                      setState(() {
                        _search = '';
                        _searching = false;
                      });
                    },
                  ),
                  hintText: 'Search...',
                  border: const UnderlineInputBorder(),
                ),
                onChanged: (String value) => setState(() => _search = value),
              )
            : const Text('Enemies & Entities'),
        leading: IconButton(
          onPressed: () => goBackOr(context, '/extra'),
          icon: const Icon(Icons.arrow_back),
        ),
        actions: [
          if (!_searching)
            IconButton(
              onPressed: () => setState(() => _searching = true),
              icon: const Icon(Icons.search),
              tooltip: 'search entities',
            ),
          IconButton(
            onPressed: () => showEntityFiltersSheet(
              context: context,
              sort: _sort,
              onSortChanged: (CatalogSort sort) => setState(() => _sort = sort),
            ),
            icon: const Icon(Icons.tune),
            tooltip: 'Show filters',
          ),
          IconButton(
            onPressed: () => _reloadCatalog(catalogAsync.error),
            icon: const Icon(Icons.refresh),
            tooltip: 'Reload enemy data',
          ),
        ],
      ),
      body: ImageFetchScopeHost(child: body),
    );
  }

  Widget _grid(List<CatalogEntry> entries, CatalogOptions options) {
    final bool compact = context.isCompact;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final int columns = catalogColumns(
          compact: compact,
          availableWidth: constraints.maxWidth,
          pref: options.columns,
        );
        return ImageFetchGridView(
          crossAxisCount: columns,
          itemCount: entries.length,
          padding: context.gridPagePadding,
          mainAxisSpacing: context.gridSpacing,
          crossAxisSpacing: context.gridSpacing,
          cacheExtent: kCardsGridCacheExtent,
          itemBuilder: (context, index, tileScope, priority) {
            final CatalogEntry entry = entries[index];
            return EntityTile(
              index: index,
              entry: entry,
              scope: tileScope,
              priority: priority,
              onTap: () => context.push('/extra/entities/${entry.id}'),
            );
          },
        );
      },
    );
  }
}
