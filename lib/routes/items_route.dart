import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/components/gamedata_status.dart';
import 'package:sagahelper/components/items/game_item_sheet.dart';
import 'package:sagahelper/components/items/game_item_tile.dart';
import 'package:sagahelper/components/saga_busy.dart';
import 'package:sagahelper/components/saga_empty.dart';
import 'package:sagahelper/components/skeleton/grid_skeleton.dart';
import 'package:sagahelper/components/traslucent_ui.dart';
import 'package:sagahelper/core/app_sheet.dart';
import 'package:sagahelper/components/image_fetch_grid.dart';
import 'package:sagahelper/core/responsive.dart';
import 'package:sagahelper/models/items/game_item.dart';
import 'package:sagahelper/models/server_state.dart' show DataState;
import 'package:sagahelper/providers/config_provider.dart';
import 'package:sagahelper/providers/gamedata_recovery.dart';
import 'package:sagahelper/providers/image_fetch_registry.dart';
import 'package:sagahelper/providers/item_table_provider.dart';
import 'package:sagahelper/providers/server_provider.dart';
import 'package:sagahelper/utils/misc.dart';

/// Orden de la lista de items.
enum ItemSort {
  sortId('In game order'),
  name('Name'),
  rarity('Rarity');

  const ItemSort(this.label);

  final String label;
}

class ItemsPage extends ConsumerStatefulWidget {
  const ItemsPage({super.key});

  @override
  ConsumerState<ItemsPage> createState() => _ItemsPageState();
}

class _ItemsPageState extends ConsumerState<ItemsPage>
    with GamedataRetryState<ItemsPage> {
  final TextEditingController _searchController = TextEditingController();

  bool _searching = false;
  String _search = '';

  /// `null` = todas las categorías.
  ItemCategory? _category = ItemCategory.material;
  ItemSort _sort = ItemSort.sortId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<GameItem> _filtered(List<GameItem> items) {
    final String needle = _search.trim().toLowerCase();
    final List<GameItem> result = items.where((GameItem item) {
      if (_category != null && item.classifyType != _category!.classifyType) {
        return false;
      }
      if (needle.isEmpty) return true;
      return item.name.toLowerCase().contains(needle) ||
          item.id.toLowerCase().contains(needle);
    }).toList();

    final Comparator<GameItem> comparator = switch (_sort) {
      ItemSort.sortId => (GameItem a, GameItem b) =>
          a.sortId.compareTo(b.sortId),
      ItemSort.name => (GameItem a, GameItem b) =>
          a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      ItemSort.rarity => (GameItem a, GameItem b) =>
          b.rarity.compareTo(a.rarity),
    };
    result.sort(comparator);
    return result;
  }

  void _openFilters() {
    showModalBottomSheet<void>(
      context: context,
      constraints: appSheetConstraints(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      enableDrag: true,
      clipBehavior: Clip.hardEdge,
      isScrollControlled: true,
      builder: (BuildContext context) => _ItemsFiltersSheet(
        initialCategory: _category,
        initialSort: _sort,
        onCategoryChanged: (ItemCategory? category) =>
            setState(() => _category = category),
        onSortChanged: (ItemSort sort) => setState(() => _sort = sort),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final translucent =
        ref.watch(configProvider.select((p) => p.useTranslucentUi));
    final itemsAsync = ref.watch(itemTableProvider);
    final downloadAsync = ref.watch(itemTableDownloadProvider);
    // Mientras se descarga el gamedata los providers fallan: se espera en vez
    // de mostrar un error que se resolverá solo.
    final bool downloading = retryingGamedata ||
        ref.watch(currentServerStateProvider).state == DataState.downloading;

    invalidateWhenGamedataSettles(
      ref,
      flows: const <GamedataFlow>{GamedataFlow.items},
    );

    final Widget body = itemsAsync.when(
      data: (ItemTableData table) {
        final List<GameItem> filtered = _filtered(table.items);
        if (filtered.isEmpty) {
          return const SagaEmpty(message: 'No items found');
        }
        return _grid(filtered);
      },
      error: (Object error, StackTrace stack) => GamedataStatusView(
        isDownloading: downloading,
        downloadingMessage: 'Updating gamedata...',
        onRetry: () => retryGamedataFromPage(
          ref,
          flow: GamedataFlow.items,
          error: error,
        ),
      ),
      // Descargando ⇒ saga; parseando el JSON ya descargado ⇒ shimmer con la
      // geometría real del grid (incluido el inset del AppBar translúcido).
      loading: () {
        if (downloading) {
          return const GamedataStatusView(isDownloading: true);
        }
        if (downloadAsync.isLoading) {
          return const SagaBusy(message: 'Updating items...');
        }
        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            return GridSkeleton(
              crossAxisCount: context.gridColumns(
                minTile: itemTileMinWidth(context),
                available: constraints.maxWidth,
              ),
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
            : const Text('Items'),
        leading: IconButton(
          onPressed: () => goBackOr(context, '/extra'),
          icon: const Icon(Icons.arrow_back),
        ),
        actions: [
          if (!_searching)
            IconButton(
              onPressed: () => setState(() => _searching = true),
              icon: const Icon(Icons.search),
              tooltip: 'search items',
            ),
          IconButton(
            onPressed: _openFilters,
            icon: Icon(
              Icons.filter_list,
              color: _category != null ? Colors.amberAccent[400] : null,
            ),
            tooltip: 'Show filters',
          ),
          IconButton(
            onPressed: () => retryGamedataFromPage(
              ref,
              flow: GamedataFlow.items,
              error: itemsAsync.error,
            ),
            icon: const Icon(Icons.refresh),
            tooltip: 'Reload item data',
          ),
        ],
      ),
      body: ImageFetchScopeHost(child: body),
    );
  }

  Widget _grid(List<GameItem> items) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final int columns = context.gridColumns(
          minTile: itemTileMinWidth(context),
          available: constraints.maxWidth,
        );
        return ImageFetchGridView(
          crossAxisCount: columns,
          itemCount: items.length,
          padding: context.gridPagePadding,
          mainAxisSpacing: context.gridSpacing,
          crossAxisSpacing: context.gridSpacing,
          cacheExtent: kCardsGridCacheExtent,
          itemBuilder: (context, index, tileScope, priority) {
            final GameItem item = items[index];
            return GameItemTile(
              index: index,
              item: item,
              scope: tileScope,
              priority: priority,
              onTap: () => showGameItemSheet(context: context, item: item),
            );
          },
        );
      },
    );
  }
}

class _ItemsFiltersSheet extends StatefulWidget {
  const _ItemsFiltersSheet({
    required this.initialCategory,
    required this.initialSort,
    required this.onCategoryChanged,
    required this.onSortChanged,
  });

  final ItemCategory? initialCategory;
  final ItemSort initialSort;
  final ValueChanged<ItemCategory?> onCategoryChanged;
  final ValueChanged<ItemSort> onSortChanged;

  @override
  State<_ItemsFiltersSheet> createState() => _ItemsFiltersSheetState();
}

class _ItemsFiltersSheetState extends State<_ItemsFiltersSheet> {
  late ItemCategory? _category;
  late ItemSort _sort;

  @override
  void initState() {
    super.initState();
    _category = widget.initialCategory;
    _sort = widget.initialSort;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Category',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8.0),
            Wrap(
              spacing: 8.0,
              runSpacing: 4.0,
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: _category == null,
                  onSelected: (_) {
                    setState(() => _category = null);
                    widget.onCategoryChanged(null);
                  },
                ),
                for (final ItemCategory category in ItemCategory.values)
                  ChoiceChip(
                    label: Text(category.label),
                    selected: _category == category,
                    onSelected: (_) {
                      setState(() => _category = category);
                      widget.onCategoryChanged(category);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 16.0),
            const Text('Order', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8.0),
            Wrap(
              spacing: 8.0,
              children: [
                for (final ItemSort sort in ItemSort.values)
                  ChoiceChip(
                    label: Text(sort.label),
                    selected: _sort == sort,
                    onSelected: (_) {
                      setState(() => _sort = sort);
                      widget.onSortChanged(sort);
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
