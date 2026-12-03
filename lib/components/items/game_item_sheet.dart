import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/components/items/game_item_tile.dart'
    show itemFallbackIcon;
import 'package:sagahelper/components/operator_info_page/operator_container.dart'
    show rarityColors;
import 'package:sagahelper/components/stored_image.dart';
import 'package:sagahelper/core/app_sheet.dart';
import 'package:sagahelper/core/global_data.dart';
import 'package:sagahelper/models/config/local_data_manager.dart';
import 'package:sagahelper/models/items/game_item.dart';
import 'package:sagahelper/providers/cache_provider.dart';

Future<void> showGameItemSheet({
  required BuildContext context,
  required GameItem item,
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
    builder: (BuildContext context) => GameItemSheet(item: item),
  );
}

class GameItemSheet extends ConsumerStatefulWidget {
  const GameItemSheet({super.key, required this.item});

  final GameItem item;

  @override
  ConsumerState<GameItemSheet> createState() => _GameItemSheetState();
}

class _GameItemSheetState extends ConsumerState<GameItemSheet> {
  static const int _collapsedStages = 4;

  bool _showAllStages = false;

  @override
  Widget build(BuildContext context) {
    final GameItem item = widget.item;
    final Color borderColor = rarityColors[item.rarity];
    final String? iconId = item.iconId;
    final List<String> stages = _stageLabels();
    final int visibleStages = _showAllStages
        ? stages.length
        : stages.length.clamp(0, _collapsedStages);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20.0, 16.0, 20.0, 24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10.0),
                    border: Border.all(color: borderColor),
                    color: borderColor.withAlpha(35),
                  ),
                  clipBehavior: Clip.hardEdge,
                  child: iconId == null
                      ? Icon(
                          itemFallbackIcon(item.category),
                          size: 28,
                          color: borderColor,
                        )
                      : Padding(
                          padding: const EdgeInsets.all(6.0),
                          child: StoredCustomImage(
                            key: ValueKey('sheet-$iconId'),
                            filename: '$iconId.png',
                            type: CacheType.itemIcon,
                            imageUrl: itemIconUrl(iconId),
                            fit: BoxFit.contain,
                            placeholder: const AssetImage(
                                'assets/placeholders/avatar.png',),
                            placeholderColor: Colors.transparent,
                            placeholderColorBlendMode: BlendMode.modulate,
                            placeholderOnError: false,
                          ),
                        ),
                ),
                const SizedBox(width: 12.0),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                      ),
                      const SizedBox(height: 4.0),
                      Text(
                        '${item.rarity}★ · ${item.category?.label ?? item.classifyType}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                      ),
                      Text(
                        item.id,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context).colorScheme.outline,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (item.description != null && item.description!.isNotEmpty) ...[
              const SizedBox(height: 16.0),
              Text(item.description!,
                  style: Theme.of(context).textTheme.bodyMedium,),
            ],
            if (item.usage != null && item.usage!.isNotEmpty) ...[
              const SizedBox(height: 12.0),
              _LabeledText(label: 'Usage', text: item.usage!),
            ],
            if (item.obtainApproach != null &&
                item.obtainApproach!.isNotEmpty) ...[
              const SizedBox(height: 12.0),
              _LabeledText(label: 'Obtained from', text: item.obtainApproach!),
            ],
            if (stages.isNotEmpty) ...[
              const SizedBox(height: 12.0),
              Text(
                'Stage drops',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                    ),
              ),
              const SizedBox(height: 4.0),
              Wrap(
                spacing: 6.0,
                runSpacing: 4.0,
                children: [
                  for (int index = 0; index < visibleStages; index++)
                    _StageChip(text: stages[index], color: borderColor),
                ],
              ),
              if (stages.length > _collapsedStages)
                TextButton(
                  onPressed: () =>
                      setState(() => _showAllStages = !_showAllStages),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 4.0),
                  ),
                  child: Text(
                    _showAllStages
                        ? 'Show less'
                        : 'Show more (${stages.length - _collapsedStages})',
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  List<String> _stageLabels() {
    final Object? table = ref.watch(cacheProvider).cachedStageTable;
    final Object? stages = table is Map ? table['stages'] : null;
    final List<String> labels = <String>[];

    for (final String stageId in widget.item.stageDropIds) {
      if (stages is! Map) {
        labels.add(stageId);
        continue;
      }
      final Object? stage = stages[stageId];
      if (stage is! Map) {
        labels.add(stageId);
        continue;
      }
      final Object? code = stage['code'];
      final Object? name = stage['name'];
      final Object? level = stage['dangerLevel'];
      final String label = [
        if (code is String) code,
        if (name is String) name,
        if (level is String) level,
      ].join(' · ');
      labels.add(label.isEmpty ? stageId : label);
    }

    return labels;
  }
}

class _LabeledText extends StatelessWidget {
  const _LabeledText({required this.label, required this.text});

  final String label;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: Theme.of(context).colorScheme.primary,
              ),
        ),
        const SizedBox(height: 2.0),
        Text(text, style: Theme.of(context).textTheme.bodyMedium),
      ],
    );
  }
}

class _StageChip extends StatelessWidget {
  const _StageChip({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6.0),
        border: Border.all(color: color.withAlpha(120)),
        color: color.withAlpha(20),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurface,
            ),
      ),
    );
  }
}
