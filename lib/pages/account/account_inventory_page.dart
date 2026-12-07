import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sagahelper/components/account/account_mismatch_panel.dart';
import 'package:sagahelper/components/items/game_item_sheet.dart';
import 'package:sagahelper/components/items/game_item_tile.dart';
import 'package:sagahelper/components/saga_busy.dart';
import 'package:sagahelper/components/saga_empty.dart';
import 'package:sagahelper/components/saga_error.dart';
import 'package:sagahelper/components/skeleton/constrained_content.dart';
import 'package:sagahelper/core/responsive.dart';
import 'package:sagahelper/models/account/account_inventory.dart';
import 'package:sagahelper/models/items/game_item.dart';
import 'package:sagahelper/providers/account/account_bootstrap.dart';
import 'package:sagahelper/providers/account/account_provider.dart';
import 'package:sagahelper/providers/gamedata_recovery.dart';
import 'package:sagahelper/providers/image_fetch_registry.dart';
import 'package:sagahelper/providers/item_table_provider.dart';
import 'package:sagahelper/utils/misc.dart';

enum _InventorySort { sortId, name, rarity, count }

class AccountInventoryPage extends ConsumerStatefulWidget {
  const AccountInventoryPage({super.key});

  @override
  ConsumerState<AccountInventoryPage> createState() =>
      _AccountInventoryPageState();
}

class _AccountInventoryPageState extends ConsumerState<AccountInventoryPage>
    with GamedataRetryState {
  final TextEditingController _searchController = TextEditingController();
  final Map<int, Object> _tileTokens = <int, Object>{};
  String _search = '';
  ItemCategory? _category;
  _InventorySort _sort = _InventorySort.sortId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AccountState account = ref.watch(accountProvider);
    final bool mismatch = ref.watch(accountMismatchProvider);
    final AsyncValue<ItemTableData> tableAsync = ref.watch(itemTableProvider);
    ensureAccountLoaded(ref);
    invalidateWhenGamedataSettles(
      ref,
      flows: const <GamedataFlow>{GamedataFlow.items},
    );

    final Widget body;
    if (account.session == null) {
      body = const SagaEmpty(
        message: 'Open the account panel from Home to sign in',
      );
    } else if (mismatch) {
      body = SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: AccountMismatchPanel(accountServer: account.session!.server),
      );
    } else if (account.snapshot == null) {
      body = account.phase == AccountPhase.error
          ? SagaError(
              message: account.errorMessage,
              onRetry: () => ref.read(accountProvider.notifier).retry(),
            )
          : const SagaBusy(message: 'Loading inventory...');
    } else if (retryingGamedata) {
      body = const SagaBusy(message: 'Retrying gamedata...');
    } else {
      body = tableAsync.when(
        loading: () => const SagaBusy(message: 'Loading item data...'),
        error: (Object error, StackTrace stackTrace) => SagaError(
          error: error,
          onRetry: () => retryGamedataFromPage(
            ref,
            flow: GamedataFlow.items,
            error: error,
          ),
        ),
        data: (ItemTableData table) => _buildInventory(
          account.snapshot!.inventory,
          table,
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Inventory'),
        leading: IconButton(
          onPressed: () => goBackOr(context, '/home'),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: ConstrainedContent(maxWidth: 1100, child: body),
    );
  }

  Widget _buildInventory(AccountInventory inventory, ItemTableData table) {
    final String needle = _search.trim().toLowerCase();
    final Map<String, GameItem> byId = <String, GameItem>{
      for (final GameItem item in table.items) item.id: item,
    };

    int unknownCount = 0;
    final List<GameItem> items = <GameItem>[];
    for (final MapEntry<String, int> entry in inventory.items.entries) {
      if (entry.value <= 0) continue;
      final GameItem? item = byId[entry.key];
      if (item == null) {
        unknownCount++;
        continue;
      }
      if (_category != null && item.classifyType != _category!.classifyType) {
        continue;
      }
      if (needle.isNotEmpty &&
          !item.name.toLowerCase().contains(needle) &&
          !item.id.toLowerCase().contains(needle)) {
        continue;
      }
      items.add(item);
    }

    items.sort((GameItem a, GameItem b) {
      switch (_sort) {
        case _InventorySort.sortId:
          return a.sortId.compareTo(b.sortId);
        case _InventorySort.name:
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        case _InventorySort.rarity:
          return b.rarity.compareTo(a.rarity);
        case _InventorySort.count:
          return (inventory.items[b.id] ?? 0)
              .compareTo(inventory.items[a.id] ?? 0);
      }
    });

    return ImageFetchScopeHost(
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final int columns = context.gridColumns(
            minTile: itemTileMinWidth(context),
            available: constraints.maxWidth,
          );
          return CustomScrollView(
            slivers: <Widget>[
              SliverToBoxAdapter(
                child: _InventoryHeader(
                  searchController: _searchController,
                  category: _category,
                  sort: _sort,
                  inventory: inventory,
                  onSearchChanged: (String value) =>
                      setState(() => _search = value),
                  onCategoryChanged: (ItemCategory? value) =>
                      setState(() => _category = value),
                  onSortChanged: (_InventorySort value) =>
                      setState(() => _sort = value),
                ),
              ),
              if (items.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: SagaEmpty(message: 'No inventory items found'),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(12.0, 4.0, 12.0, 0),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      mainAxisSpacing: context.gridSpacing,
                      crossAxisSpacing: context.gridSpacing,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (BuildContext context, int index) {
                        final GameItem item = items[index];
                        return GameItemTile(
                          index: index,
                          item: item,
                          scope: _tileTokens.putIfAbsent(index, Object.new),
                          count: inventory.items[item.id] ?? 0,
                          onTap: () => showGameItemSheet(
                            context: context,
                            item: item,
                          ),
                        );
                      },
                      childCount: items.length,
                    ),
                  ),
                ),
              if (unknownCount > 0)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16.0, 10.0, 16.0, 0),
                    child: Text(
                      '$unknownCount items not in current gamedata',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.outline,
                        fontSize: 12.0,
                      ),
                    ),
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 28.0)),
            ],
          );
        },
      ),
    );
  }
}

class _InventoryHeader extends StatelessWidget {
  const _InventoryHeader({
    required this.searchController,
    required this.category,
    required this.sort,
    required this.inventory,
    required this.onSearchChanged,
    required this.onCategoryChanged,
    required this.onSortChanged,
  });

  final TextEditingController searchController;
  final ItemCategory? category;
  final _InventorySort sort;
  final AccountInventory inventory;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<ItemCategory?> onCategoryChanged;
  final ValueChanged<_InventorySort> onSortChanged;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12.0, 8.0, 12.0, 8.0),
      child: Card(
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18.0),
          side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.5)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12.0, 12.0, 12.0, 10.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              TextField(
                controller: searchController,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: 'Search inventory...',
                  filled: true,
                  fillColor: colors.surfaceContainerLow,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14.0),
                    borderSide: BorderSide.none,
                  ),
                  isDense: true,
                ),
                onChanged: onSearchChanged,
              ),
              const SizedBox(height: 10.0),
              _CurrencyWrap(inventory: inventory),
              const SizedBox(height: 10.0),
              Row(
                children: <Widget>[
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: <Widget>[
                          _CategoryChip(
                            label: 'All',
                            selected: category == null,
                            onSelected: () => onCategoryChanged(null),
                          ),
                          for (final ItemCategory value in ItemCategory.values)
                            _CategoryChip(
                              label: value.label,
                              selected: category == value,
                              onSelected: () => onCategoryChanged(value),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6.0),
                  PopupMenuButton<_InventorySort>(
                    tooltip: 'Sort',
                    icon: const Icon(Icons.sort),
                    initialValue: sort,
                    onSelected: onSortChanged,
                    itemBuilder: (BuildContext context) =>
                        <PopupMenuEntry<_InventorySort>>[
                      const PopupMenuItem<_InventorySort>(
                        value: _InventorySort.sortId,
                        child: Text('In-game order'),
                      ),
                      const PopupMenuItem<_InventorySort>(
                        value: _InventorySort.name,
                        child: Text('Name'),
                      ),
                      const PopupMenuItem<_InventorySort>(
                        value: _InventorySort.rarity,
                        child: Text('Rarity'),
                      ),
                      const PopupMenuItem<_InventorySort>(
                        value: _InventorySort.count,
                        child: Text('Count'),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6.0),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onSelected(),
        visualDensity: VisualDensity.compact,
        showCheckmark: false,
      ),
    );
  }
}

class _CurrencyWrap extends StatelessWidget {
  const _CurrencyWrap({required this.inventory});

  final AccountInventory inventory;

  static final NumberFormat _number = NumberFormat.compact(locale: 'en');

  static const Color _lmdColor = Color(0xFF3F8FD8);
  static const Color _orundumColor = Color(0xFFE05252);
  static const Color _originiteColor = Color(0xFFF2C94C);
  static const Color _yellowCertColor = Color(0xFFE0A92E);
  static const Color _greenCertColor = Color(0xFF45A85A);

  @override
  Widget build(BuildContext context) {
    final List<(IconData, String, int, Color)> currencies =
        <(IconData, String, int, Color)>[
      (Icons.paid_outlined, 'LMD', inventory.lmd, _lmdColor),
      (
        Icons.diamond_outlined,
        'Orundum',
        inventory.countOf(AccountItemId.orundum),
        _orundumColor,
      ),
      (
        Icons.workspace_premium_outlined,
        'Originite',
        inventory.countOf(AccountItemId.originitePrime),
        _originiteColor,
      ),
      (
        Icons.military_tech_outlined,
        'Yellow',
        inventory.countOf(AccountItemId.yellowCert),
        _yellowCertColor,
      ),
      (
        Icons.workspace_premium_outlined,
        'Green',
        inventory.countOf(AccountItemId.greenCert),
        _greenCertColor,
      ),
    ];
    return Wrap(
      spacing: 8.0,
      runSpacing: 6.0,
      children: currencies
          .map(
            ((IconData, String, int, Color) entry) => _CurrencyPill(
              icon: entry.$1,
              label: entry.$2,
              value: _number.format(entry.$3),
              color: entry.$4,
            ),
          )
          .toList(),
    );
  }
}

class _CurrencyPill extends StatelessWidget {
  const _CurrencyPill({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9.0, vertical: 6.0),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10.0),
        border: Border.all(color: color.withValues(alpha: 0.32)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 16.0, color: color),
          const SizedBox(width: 5.0),
          Text(
            label,
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: 11.0,
            ),
          ),
          const SizedBox(width: 4.0),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 12.0,
            ),
          ),
        ],
      ),
    );
  }
}
