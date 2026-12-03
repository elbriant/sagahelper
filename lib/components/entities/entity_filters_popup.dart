import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/components/styled_buttons.dart';
import 'package:sagahelper/core/app_sheet.dart';
import 'package:sagahelper/core/operator_grid.dart';
import 'package:sagahelper/core/responsive.dart';
import 'package:sagahelper/models/config/config_manager.dart';
import 'package:sagahelper/models/entities/catalog_entry.dart';
import 'package:sagahelper/models/entities/catalog_options.dart';
import 'package:sagahelper/providers/config_provider.dart';

/// Hoja de customización del visor de entidades: qué se ve, en qué orden y
/// cuántas columnas.
Future<void> showEntityFiltersSheet({
  required BuildContext context,
  required CatalogSort sort,
  required void Function(CatalogSort sort) onSortChanged,
}) {
  return showModalBottomSheet<void>(
    context: context,
    constraints: appSheetConstraints(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    enableDrag: true,
    clipBehavior: Clip.hardEdge,
    isScrollControlled: true,
    builder: (BuildContext context) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 24.0),
        child: _EntityFiltersBody(
          initialSort: sort,
          onSortChanged: onSortChanged,
        ),
      ),
    ),
  );
}

/// Los ajustes salen del `configProvider` (reactivo): así los chips reflejan
/// el cambio al momento. El orden es estado de la página y se avisa por callback.
class _EntityFiltersBody extends ConsumerStatefulWidget {
  const _EntityFiltersBody({
    required this.initialSort,
    required this.onSortChanged,
  });

  final CatalogSort initialSort;
  final void Function(CatalogSort sort) onSortChanged;

  @override
  ConsumerState<_EntityFiltersBody> createState() => _EntityFiltersBodyState();
}

class _EntityFiltersBodyState extends ConsumerState<_EntityFiltersBody> {
  late CatalogSort _sort;

  @override
  void initState() {
    super.initState();
    _sort = widget.initialSort;
  }

  void _save(CatalogOptions updated) {
    ref.read(configProvider.notifier).updateSettings(
          ConfigKeys.entityViewerSettings,
          updated.toJsonString(),
        );
  }

  @override
  Widget build(BuildContext context) {
    final CatalogOptions options =
        ref.watch(configProvider.select((p) => p.entityViewerOptions));
    final (int minColumns, int maxColumns) =
        catalogColumnsRange(context.isCompact);
    final int columns = options.columns <= 0
        ? 0
        : options.columns.clamp(minColumns, maxColumns);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('Show', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8.0),
        Wrap(
          spacing: 8.0,
          runSpacing: 4.0,
          children: [
            for (final CatalogKind kind in CatalogKind.values)
              FilterChip(
                label: Text(kind.label),
                selected: options.kinds.contains(kind),
                onSelected: (bool selected) {
                  final Set<CatalogKind> kinds =
                      Set<CatalogKind>.from(options.kinds);
                  if (selected) {
                    kinds.add(kind);
                  } else {
                    kinds.remove(kind);
                  }
                  if (kinds.isEmpty) return;
                  _save(options.copyWith(kinds: kinds));
                },
              ),
          ],
        ),
        SwitchListTile(
          title: const Text('Show variants'),
          subtitle: const Text('Enemies with the _2, _3… suffix'),
          value: options.showVariants,
          onChanged: (bool value) =>
              _save(options.copyWith(showVariants: value)),
        ),
        SwitchListTile(
          title: const Text('Show hidden enemies'),
          subtitle: const Text('Enemies hidden in the in-game handbook'),
          value: options.showHiddenEnemies,
          onChanged: (bool value) =>
              _save(options.copyWith(showHiddenEnemies: value)),
        ),
        const Divider(),
        const Text('Order', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8.0),
        Wrap(
          spacing: 8.0,
          children: [
            for (final CatalogSort option in CatalogSort.values)
              ChoiceChip(
                label: Text(option.label),
                selected: _sort == option,
                onSelected: (_) {
                  setState(() => _sort = option);
                  widget.onSortChanged(option);
                },
              ),
          ],
        ),
        const Divider(),
        Row(
          children: [
            const Expanded(
                flex: 3, child: Center(child: Text('Cards per row')),),
            Expanded(
              flex: 7,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LilButton(
                    icon: const Icon(Icons.remove, size: 16),
                    deactivated: columns <= 0 || columns <= minColumns,
                    fun: () => _save(
                      options.copyWith(
                        columns: (columns - 1).clamp(minColumns, maxColumns),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 72,
                    child: Text(
                      columns == 0 ? 'Auto' : '$columns',
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(width: 8),
                  LilButton(
                    icon: const Icon(Icons.add, size: 16),
                    deactivated: columns >= maxColumns,
                    fun: () => _save(
                      options.copyWith(
                        columns: (columns + 1).clamp(minColumns, maxColumns),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Auto'),
                    selected: columns == 0,
                    onSelected: (_) => _save(options.copyWith(columns: 0)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
