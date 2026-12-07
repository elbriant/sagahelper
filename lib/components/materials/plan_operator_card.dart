import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/components/operator_info_page/operator_container.dart'
    show rarityColors;
import 'package:sagahelper/components/stored_image.dart';
import 'package:sagahelper/components/styled_buttons.dart';
import 'package:sagahelper/core/global_data.dart';
import 'package:sagahelper/core/materials/material_costs.dart';
import 'package:sagahelper/models/config/local_data_manager.dart';
import 'package:sagahelper/models/materials/operator_plan_entry.dart';
import 'package:sagahelper/models/operator.dart';
import 'package:sagahelper/providers/cache_provider.dart';
import 'package:sagahelper/providers/material_plan_provider.dart';
import 'package:sagahelper/utils/extensions.dart';

/// Tarjeta de un operador del plan: elite, nivel, skills y módulos objetivo.
class PlanOperatorCard extends ConsumerWidget {
  const PlanOperatorCard({
    super.key,
    required this.operator,
    required this.entry,
  });

  final Operator operator;
  final OperatorPlanEntry entry;

  void _update(
    WidgetRef ref,
    OperatorPlanEntry Function(OperatorPlanEntry entry) transform,
  ) {
    ref
        .read(materialPlanProvider.notifier)
        .updateOperator(entry.operatorId, transform);
  }

  int _maxLevelOf(int elite) {
    if (elite < 0 || elite >= operator.phases.length) return 1;
    final Object? value = operator.phases[elite]['maxLevel'];
    return value is num ? value.toInt() : 1;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Map<String, dynamic>? skillTable =
        ref.read(cacheProvider).cachedSkillTable;
    final Map<String, dynamic> equipDict = (ref
            .read(cacheProvider)
            .cachedModInfoTable?['equipDict'] as Map<String, dynamic>?) ??
        const <String, dynamic>{};
    final int maxElite = operator.phases.length - 1;
    final int maxLevel = _maxLevelOf(entry.toElite);
    final ThemeData theme = Theme.of(context);
    // El módulo ORIGINAL (INITIAL) lo trae todo operador y no se mejora.
    final List<MapEntry<String, int>> modules =
        entry.moduleStages.entries.where((MapEntry<String, int> module) {
      final Object? info = equipDict[module.key];
      return !(info is Map && info['type'] == 'INITIAL');
    }).toList();

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 5.0),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16.0),
        side: BorderSide(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14.0, 10.0, 10.0, 14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10.0),
                  child: SizedBox(
                    width: 42,
                    height: 42,
                    child: StoredCustomImage(
                      filename: operatorAvatarCacheFilename(operator.id),
                      type: CacheType.operatorAvatar,
                      imageUrl: operatorAvatarUrl(operator.id),
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(width: 10.0),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        operator.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        '${operator.rarity}★ · ${operator.subProfessionString}',
                        style: TextStyle(
                          color: rarityColors[operator.rarity],
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => ref
                      .read(materialPlanProvider.notifier)
                      .removeOperator(entry.operatorId),
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Remove from plan',
                ),
              ],
            ),
            const SizedBox(height: 8.0),
            _ControlRow(
              label: 'Elite',
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (int elite = 0; elite <= maxElite; elite++)
                    LilButton(
                      selected: entry.toElite == elite,
                      fun: () => _update(
                        ref,
                        (OperatorPlanEntry current) => current.copyWith(
                          toElite: elite,
                          toLevel: elite == current.toElite
                              ? current.toLevel
                              : _maxLevelOf(elite),
                        ),
                      ),
                      icon: ImageIcon(
                        AssetImage('assets/elite/elite_$elite.png'),
                        color: Colors.grey[200],
                      ),
                    ),
                ],
              ),
            ),
            _ControlRow(
              label: 'Level',
              child: Row(
                children: [
                  Expanded(
                    child: Slider(
                      value: entry.toLevel
                          .toDouble()
                          .clamp(1, maxLevel.toDouble()),
                      min: 1,
                      max: maxLevel.toDouble(),
                      divisions: maxLevel,
                      label: '${entry.toLevel}',
                      onChanged: (double value) => _update(
                        ref,
                        (OperatorPlanEntry current) =>
                            current.copyWith(toLevel: value.round()),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 28,
                    child: Text(
                      '${entry.toLevel}',
                      textAlign: TextAlign.end,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
            if (operator.skills.isNotEmpty) const _GroupLabel(text: 'Skills'),
            for (int index = 0; index < operator.skills.length; index++)
              _SkillRow(
                operator: operator,
                index: index,
                level: index < entry.skillLevels.length
                    ? entry.skillLevels[index]
                    : 1,
                skillTable: skillTable,
                onChanged: (int value) => _update(
                  ref,
                  (OperatorPlanEntry current) {
                    final List<int> levels = List<int>.generate(
                      operator.skills.length,
                      (int skillIndex) =>
                          skillIndex < current.skillLevels.length
                              ? current.skillLevels[skillIndex]
                              : 1,
                    );
                    levels[index] = value;
                    return current.copyWith(skillLevels: levels);
                  },
                ),
              ),
            if (modules.isNotEmpty) const _GroupLabel(text: 'Modules'),
            for (final MapEntry<String, int> module in modules)
              _ModuleRow(
                moduleId: module.key,
                stage: module.value,
                equipDict: equipDict,
                onChanged: (int stage) => _update(
                  ref,
                  (OperatorPlanEntry current) => current.copyWith(
                    moduleStages: <String, int>{
                      ...current.moduleStages,
                      module.key: stage,
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14.0, bottom: 4.0),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          color: Theme.of(context).colorScheme.primary,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.1,
        ),
      ),
    );
  }
}

class _ControlRow extends StatelessWidget {
  const _ControlRow({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 64,
          child: Text(
            label,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
            ),
          ),
        ),
        Expanded(child: child),
      ],
    );
  }
}

/// Fila de skill: icono, nombre, slider y nivel (1-7, M1-M3).
class _SkillRow extends StatelessWidget {
  const _SkillRow({
    required this.operator,
    required this.index,
    required this.level,
    required this.skillTable,
    required this.onChanged,
  });

  final Operator operator;
  final int index;
  final int level;
  final Map<String, dynamic>? skillTable;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final Object? rawSkill =
        index < operator.skills.length ? operator.skills[index] : null;
    final Object? skillId = rawSkill is Map ? rawSkill['skillId'] : null;
    final Map<String, dynamic>? table = skillTable;
    final Object? detail =
        skillId is String && table != null ? table[skillId] : null;

    String name = 'Skill ${index + 1}';
    String? iconId;
    if (detail is Map) {
      final Object? levels = detail['levels'];
      if (levels is List && levels.isNotEmpty && levels.first is Map) {
        final Object? levelName = (levels.first as Map)['name'];
        if (levelName is String) name = levelName;
      }
      final Object? detailIcon = detail['iconId'];
      if (detailIcon is String) iconId = detailIcon;
    }

    final String iconKey = iconId ?? (skillId is String ? skillId : 'unknown');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.0),
      child: Row(
        children: [
          SizedBox(
            width: 22,
            height: 22,
            child: StoredFadeInImage(
              key: ValueKey('plan-skill-$iconKey'),
              filename: '$iconKey.png',
              type: CacheType.skillIcon,
              imageUrl: '$kSkillRepo/skill_icon_$iconKey.png'.githubEncode(),
              width: 22,
              height: 22,
            ),
          ),
          const SizedBox(width: 6.0),
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
          ),
          SizedBox(
            width: 150.0,
            child: Slider(
              value: level.toDouble().clamp(1, 10),
              min: 1,
              max: 10,
              divisions: 9,
              label: skillLevelLabel(level),
              onChanged: (double value) => onChanged(value.round()),
            ),
          ),
          SizedBox(
            width: 32.0,
            child: Text(
              skillLevelLabel(level),
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

/// Fila de módulo: icono, nombre y botones de etapa (0 = sin módulo).
class _ModuleRow extends StatelessWidget {
  const _ModuleRow({
    required this.moduleId,
    required this.stage,
    required this.equipDict,
    required this.onChanged,
  });

  final String moduleId;
  final int stage;
  final Map<String, dynamic> equipDict;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final Object? info = equipDict[moduleId];
    String name = 'Module';
    String? typeIcon;
    if (info is Map) {
      final Object? first = info['typeName1'];
      final Object? second = info['typeName2'];
      final String joined = <String>[
        if (first is String) first,
        if (second is String) second,
      ].join(' ');
      if (joined.isNotEmpty) name = joined;
      final Object? icon = info['typeIcon'];
      if (icon is String) typeIcon = icon;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.0),
      child: Row(
        children: [
          SizedBox(
            width: 22,
            height: 22,
            child: typeIcon == null
                ? const Icon(Icons.extension_outlined, size: 16)
                : StoredFadeInImage(
                    key: ValueKey('plan-mod-$typeIcon'),
                    filename: '$typeIcon.png',
                    type: CacheType.moduleIcon,
                    imageUrl: moduleIconUrl(typeIcon).githubEncode(),
                    width: 22,
                    height: 22,
                  ),
          ),
          const SizedBox(width: 6.0),
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int value = 0; value <= 3; value++)
                LilButton(
                  selected: stage == value,
                  fun: () => onChanged(value),
                  icon: Text(
                    '$value',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
