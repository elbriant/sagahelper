import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/components/materials/material_chip.dart';
import 'package:sagahelper/components/stored_image.dart';
import 'package:sagahelper/core/global_data.dart';
import 'package:sagahelper/core/materials/exp_cards.dart';
import 'package:sagahelper/core/materials/material_shortfall.dart';
import 'package:sagahelper/models/account/account_inventory.dart';
import 'package:sagahelper/models/config/local_data_manager.dart';
import 'package:sagahelper/models/items/game_item.dart';
import 'package:sagahelper/models/materials/material_bag.dart';
import 'package:sagahelper/models/materials/material_step.dart';
import 'package:sagahelper/providers/account/account_provider.dart';
import 'package:sagahelper/providers/item_table_provider.dart';

/// Lista de materiales de un cálculo: chips por material, LMD y EXP.
///
/// Con [steps] ofrece el conmutador **Summary / By phase**: el resumen agrega
/// todo el coste y por fase desglosa qué pide cada promoción, tramo de niveles,
/// nivel de skill o etapa de módulo.
class MaterialCostList extends ConsumerStatefulWidget {
  const MaterialCostList({
    super.key,
    this.title,
    required this.bag,
    this.steps,
    this.defaultByStep = true,
    this.accountMode = false,
  });

  /// Título de la sección (opcional).
  final String? title;

  final MaterialBag bag;

  /// Desglose por fase; si es null no se muestra el conmutador.
  final List<MaterialStep>? steps;

  /// Vista inicial del conmutador; la ficha de cuenta abre en resumen.
  final bool defaultByStep;

  /// Solo la ficha de cuenta compara contra el inventario real.
  final bool accountMode;

  @override
  ConsumerState<MaterialCostList> createState() => _MaterialCostListState();
}

class _MaterialCostListState extends ConsumerState<MaterialCostList> {
  late bool _byStep = widget.defaultByStep;

  @override
  Widget build(BuildContext context) {
    final AsyncValue<ItemTableData> table = ref.watch(itemTableProvider);
    final ItemTableData? data = table.asData?.value;
    final Map<String, GameItem> byId = <String, GameItem>{
      for (final GameItem item in data?.items ?? const <GameItem>[])
        item.id: item,
    };
    final Map<String, int> expCards = data?.expCards ?? const <String, int>{};
    final List<MaterialStep>? steps = widget.steps;
    final AccountInventory? inventory =
        widget.accountMode ? ref.watch(accountInventoryProvider) : null;
    int availableExp = 0;
    if (inventory != null) {
      for (final MapEntry<String, int> card in expCards.entries) {
        availableExp += inventory.countOf(card.key) * card.value;
      }
    }
    final MaterialBag missing = inventory == null
        ? MaterialBag.empty
        : missingMaterialBag(
            widget.bag,
            inventory,
            expAvailable: availableExp,
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.title != null) ...[
          Text(
            widget.title!,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 10.0),
        ],
        if (inventory != null && !missing.isEmpty) ...[
          const _SectionLabel(text: 'Missing from inventory'),
          const SizedBox(height: 6.0),
          Wrap(
            spacing: 8.0,
            runSpacing: 8.0,
            children: <Widget>[
              for (final MapEntry<String, int> item in missing.items.entries)
                MaterialChip(
                  count: item.value,
                  itemId: item.key,
                  item: byId[item.key],
                ),
            ],
          ),
          if (missing.lmd > 0)
            _CurrencyRow(
              label: 'LMD missing',
              amount: missing.lmd,
              iconId: 'GOLD',
            ),
          if (missing.exp > 0)
            _CurrencyRow(
              label: 'EXP missing',
              amount: missing.exp,
              iconId: 'sprite_exp_card_t1',
            ),
          const Divider(height: 20.0),
        ],
        if (steps != null && steps.length > 1) ...[
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<bool>(
              segments: const <ButtonSegment<bool>>[
                ButtonSegment<bool>(value: false, label: Text('Summary')),
                ButtonSegment<bool>(value: true, label: Text('By phase')),
              ],
              selected: <bool>{_byStep},
              onSelectionChanged: (Set<bool> selection) {
                setState(() => _byStep = selection.first);
              },
              style: const ButtonStyle(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              expandedInsets: EdgeInsets.zero,
            ),
          ),
          const SizedBox(height: 12.0),
        ],
        if (_byStep && steps != null)
          _StepsView(steps: steps, byId: byId, expCards: expCards)
        else
          _SummaryView(
            bag: widget.bag,
            byId: byId,
            expCards: expCards,
            missingItems: data == null,
          ),
      ],
    );
  }
}

class _SummaryView extends StatelessWidget {
  const _SummaryView({
    required this.bag,
    required this.byId,
    required this.expCards,
    required this.missingItems,
  });

  final MaterialBag bag;
  final Map<String, GameItem> byId;
  final Map<String, int> expCards;
  final bool missingItems;

  @override
  Widget build(BuildContext context) {
    final List<MapEntry<String, int>> materials = bag.items.entries.toList()
      ..sort((MapEntry<String, int> a, MapEntry<String, int> b) {
        final int rarityA = byId[a.key]?.rarity ?? 0;
        final int rarityB = byId[b.key]?.rarity ?? 0;
        if (rarityA != rarityB) return rarityB.compareTo(rarityA);
        return a.key.compareTo(b.key);
      });

    final Map<String, int> cards = expCardsFor(bag.exp, expCards);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (bag.isEmpty)
          Text(
            'No materials needed',
            style: TextStyle(color: Theme.of(context).colorScheme.outline),
          )
        else ...[
          if (materials.isNotEmpty) ...[
            const _SectionLabel(text: 'Materials'),
            const SizedBox(height: 6.0),
            Wrap(
              spacing: 8.0,
              runSpacing: 8.0,
              children: [
                for (final MapEntry<String, int> material in materials)
                  MaterialChip(
                    count: material.value,
                    itemId: material.key,
                    item: byId[material.key],
                  ),
              ],
            ),
            const SizedBox(height: 12.0),
          ],
          if (bag.lmd > 0)
            _CurrencyRow(
              label: 'LMD',
              amount: bag.lmd,
              iconId: 'GOLD',
            ),
          if (bag.exp > 0) ...[
            _CurrencyRow(
              label: 'EXP',
              amount: bag.exp,
              iconId: 'sprite_exp_card_t1',
            ),
            if (cards.isNotEmpty) ...[
              const SizedBox(height: 6.0),
              const _SectionLabel(text: 'EXP cards'),
              const SizedBox(height: 4.0),
              Wrap(
                spacing: 8.0,
                runSpacing: 8.0,
                children: [
                  for (final MapEntry<String, int> card in cards.entries)
                    MaterialChip(
                      count: card.value,
                      itemId: card.key,
                      item: byId[card.key],
                    ),
                ],
              ),
            ],
          ],
        ],
        if (missingItems) ...[
          const SizedBox(height: 12.0),
          Text(
            'Item names and icons are not downloaded yet.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.outline,
              fontSize: 12,
            ),
          ),
        ],
      ],
    );
  }
}

class _StepsView extends StatelessWidget {
  const _StepsView({
    required this.steps,
    required this.byId,
    required this.expCards,
  });

  final List<MaterialStep> steps;
  final Map<String, GameItem> byId;
  final Map<String, int> expCards;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final MaterialStep step in steps) ...[
          Padding(
            padding: const EdgeInsets.only(top: 8.0),
            child: Row(
              children: [
                if (step.completed) ...[
                  Icon(Icons.check_circle, size: 15.0, color: colors.primary),
                  const SizedBox(width: 5.0),
                ],
                Expanded(
                  child: Text(
                    step.label,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: step.completed ? colors.outline : null,
                    ),
                  ),
                ),
                if (step.completed)
                  Text(
                    'Completed',
                    style: TextStyle(fontSize: 11, color: colors.primary),
                  )
                else ...<Widget>[
                  if (step.bag.lmd > 0)
                    Text(
                      '${step.bag.lmd} LMD',
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  if (step.bag.exp > 0) ...[
                    const SizedBox(width: 8.0),
                    Text(
                      '${step.bag.exp} EXP',
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
          const SizedBox(height: 4.0),
          if (step.completed)
            const SizedBox.shrink()
          else if (step.bag.isEmpty)
            Text(
              'No materials',
              style: TextStyle(color: colors.outline, fontSize: 12),
            )
          else ...[
            if (step.bag.items.isNotEmpty)
              Wrap(
                spacing: 8.0,
                runSpacing: 8.0,
                children: [
                  for (final MapEntry<String, int> material
                      in step.bag.items.entries)
                    MaterialChip(
                      count: material.value,
                      itemId: material.key,
                      item: byId[material.key],
                    ),
                ],
              ),
            // Tarjetas de EXP estimadas para este tramo de niveles.
            if (step.bag.exp > 0) ...[
              if (step.bag.items.isNotEmpty) const SizedBox(height: 8.0),
              Wrap(
                spacing: 8.0,
                runSpacing: 8.0,
                children: [
                  for (final MapEntry<String, int> card
                      in expCardsFor(step.bag.exp, expCards).entries)
                    MaterialChip(
                      count: card.value,
                      itemId: card.key,
                      item: byId[card.key],
                    ),
                ],
              ),
            ],
          ],
        ],
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: Theme.of(context).colorScheme.primary,
          ),
    );
  }
}

class _CurrencyRow extends StatelessWidget {
  const _CurrencyRow({
    required this.label,
    required this.amount,
    required this.iconId,
  });

  final String label;
  final int amount;
  final String iconId;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 26,
          height: 26,
          child: StoredCustomImage(
            key: ValueKey('currency-$iconId'),
            filename: '$iconId.png',
            type: CacheType.itemIcon,
            imageUrl: itemIconUrl(iconId),
            fit: BoxFit.contain,
            placeholder: const AssetImage('assets/placeholders/avatar.png'),
            placeholderColor: Colors.transparent,
            placeholderColorBlendMode: BlendMode.modulate,
            placeholderOnError: false,
          ),
        ),
        const SizedBox(width: 8.0),
        Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(width: 8.0),
        Text(
          '$amount',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
      ],
    );
  }
}
