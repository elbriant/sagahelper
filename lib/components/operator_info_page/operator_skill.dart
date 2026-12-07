import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:sagahelper/components/materials/material_cost_button.dart';
import 'package:sagahelper/components/materials/material_cost_sheet.dart';
import 'package:sagahelper/components/shimmer_loading_mask.dart';
import 'package:sagahelper/core/materials/material_costs.dart';
import 'package:sagahelper/models/account/account_operator.dart';
import 'package:sagahelper/models/config/local_data_manager.dart';
import 'package:sagahelper/models/materials/material_bag.dart';
import 'package:sagahelper/models/materials/material_baseline.dart';
import 'package:sagahelper/providers/account/account_provider.dart';
import 'package:sagahelper/providers/cache_provider.dart';
import 'package:sagahelper/providers/config_provider.dart';
import 'package:sagahelper/providers/operator_context_provider.dart';
import 'package:sagahelper/providers/operator_material_provider.dart';
import 'package:sagahelper/utils/operator_calc.dart';
import 'package:styled_text/styled_text.dart';

import 'package:sagahelper/components/entity_card.dart';
import 'package:sagahelper/components/range_tile.dart';
import 'package:sagahelper/components/slider_selector.dart';
import 'package:sagahelper/components/stored_image.dart';
import 'package:sagahelper/components/styled_buttons.dart';
import 'package:sagahelper/core/global_data.dart';
import 'package:sagahelper/components/entity.dart';
import 'package:sagahelper/models/operator.dart';
import 'package:sagahelper/providers/style_provider.dart';
import 'package:sagahelper/utils/extensions.dart';

int accountSkillLevelIndex(
  AccountOperatorProgress? progress,
  Map<dynamic, dynamic> operatorSkill,
) {
  if (progress == null) return 0;
  final String skillId = operatorSkill['skillId'] is String
      ? operatorSkill['skillId'] as String
      : '';
  for (final AccountOperatorSkill skill in progress.skills) {
    if (skill.skillId == skillId) {
      if (!skill.unlock) return 0;
      return (skill.effectiveLevel - 1).clamp(0, 9).toInt();
    }
  }
  return 0;
}

String _skillTitle(int level) =>
    level <= 7 ? 'Lv $level' : skillLevelLabel(level);

List<Map<String, dynamic>> computeSkills(List input) {
  // 0 operator, 1 skillTable

  List<Map<String, dynamic>> s = [];

  if (input[0].skills.isNotEmpty) {
    for (Map skill in input[0].skills) {
      String skillId = skill['skillId'];
      s.add(
        input[1][skillId],
      );
    }
  }

  return s;
}

class OperatorSkill extends ConsumerStatefulWidget {
  const OperatorSkill({
    super.key,
    required this.operator,
  });

  final Operator operator;

  @override
  ConsumerState<OperatorSkill> createState() => _OperatorSkillState();
}

class _OperatorSkillState extends ConsumerState<OperatorSkill> {
  late Future<List<Map<String, dynamic>>> skillDetails;
  late int skill;
  late int skillLevel;

  @override
  void initState() {
    super.initState();
    skillDetails = compute(
      computeSkills,
      [
        widget.operator,
        ref.read(cacheProvider).cachedSkillTable!,
      ],
    );
  }

  List<Widget> dataWidgets(Map skillDetailLv) {
    List<Widget?> widgets = [];
    final EdgeInsets lPadding = const EdgeInsets.all(2.0);
    final EdgeInsets lRightPadding = const EdgeInsets.only(right: 6.0);
    final double textScale = 0.8;
    widgets.add(
      switch (skillDetailLv["spData"]["spType"]) {
        "INCREASE_WITH_TIME" => Container(
            height: 40,
            width: 72,
            margin: lRightPadding,
            decoration: BoxDecoration(
              color: ref.read(styleProvider).colors.green,
              borderRadius: BorderRadius.circular(8.0),
              border: Border.all(
                color: ref.read(styleProvider).colors.green,
                strokeAlign: BorderSide.strokeAlignInside,
                width: 2.0,
              ),
            ),
            padding: lPadding,
            child: Text(
              'Per Second Recovery',
              softWrap: true,
              textAlign: TextAlign.center,
              textScaler: TextScaler.linear(textScale),
              style: TextStyle(
                color: ref.read(styleProvider).colors.onGreen,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        "INCREASE_WHEN_ATTACK" => Container(
            height: 40,
            width: 72,
            margin: lRightPadding,
            decoration: BoxDecoration(
              color: ref.read(styleProvider).colors.red,
              borderRadius: BorderRadius.circular(8.0),
              border: Border.all(
                color: ref.read(styleProvider).colors.red,
                strokeAlign: BorderSide.strokeAlignInside,
                width: 2.0,
              ),
            ),
            padding: lPadding,
            child: Text(
              'Offensive Recovery',
              softWrap: true,
              textAlign: TextAlign.center,
              textScaler: TextScaler.linear(textScale),
              style: TextStyle(
                color: ref.read(styleProvider).colors.onRed,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        "INCREASE_WHEN_TAKEN_DAMAGE" => Container(
            height: 40,
            width: 72,
            margin: lRightPadding,
            decoration: BoxDecoration(
              color: ref.read(styleProvider).colors.yellow,
              borderRadius: BorderRadius.circular(8.0),
              border: Border.all(
                color: ref.read(styleProvider).colors.yellow,
                strokeAlign: BorderSide.strokeAlignInside,
                width: 2.0,
              ),
            ),
            padding: lPadding,
            child: Text(
              'Deffensive Recovery',
              softWrap: true,
              textAlign: TextAlign.center,
              textScaler: TextScaler.linear(textScale),
              style: TextStyle(
                color: ref.read(styleProvider).colors.onYellow,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        _ => null,
      },
    );

    widgets.add(
      switch (skillDetailLv["skillType"]) {
        "MANUAL" => Container(
            height: 40,
            width: 72,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(8.0),
              border: Border.all(
                color: Theme.of(context).colorScheme.outline,
                strokeAlign: BorderSide.strokeAlignInside,
                width: 2.0,
              ),
            ),
            padding: lPadding,
            child: Text(
              'Manual Trigger',
              softWrap: true,
              textAlign: TextAlign.center,
              textScaler: TextScaler.linear(textScale),
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        "AUTO" => Container(
            height: 40,
            width: 72,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.inverseSurface,
              borderRadius: BorderRadius.circular(8.0),
              border: Border.all(
                color: Theme.of(context).colorScheme.outline,
                strokeAlign: BorderSide.strokeAlignInside,
                width: 2.0,
              ),
            ),
            padding: lPadding,
            child: Text(
              'Auto Trigger',
              softWrap: true,
              textAlign: TextAlign.center,
              textScaler: TextScaler.linear(textScale),
              style: TextStyle(
                color: Theme.of(context).colorScheme.onInverseSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        "PASSIVE" => Container(
            height: 40,
            width: 72,
            decoration: BoxDecoration(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(8.0),
              border: Border.all(
                color: Theme.of(context).colorScheme.outline,
                strokeAlign: BorderSide.strokeAlignInside,
                width: 2.0,
              ),
            ),
            padding: lPadding,
            child: Center(
              child: Text(
                'Passive',
                softWrap: true,
                textAlign: TextAlign.center,
                textScaler: TextScaler.linear(textScale),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.outline,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        _ => null,
      },
    );
    return widgets.nullParser();
  }

  List<Widget> lilDataWidgets(Map skillDetail) {
    List<Widget?> widgets = [];

    final Color textColor = Theme.of(context).colorScheme.onSecondary;
    final Color contrastColor = Theme.of(context).colorScheme.secondary;

    widgets.add(
      DiffChip(
        icon: Icons.bolt,
        label: 'SP Cost',
        value: (skillDetail["levels"][skillLevel]["spData"]["spCost"] as int)
            .toString(),
        color: textColor,
        backgroundColor: contrastColor,
        axis: skillLevel == 0
            ? AxisDirection.left
            : OperatorCalc.valueDifference(
                skillDetail["levels"][skillLevel]["spData"]["spCost"],
                skillDetail["levels"][skillLevel - 1]["spData"]["spCost"],
              ),
      ),
    );

    widgets.add(
      DiffChip(
        icon: Icons.play_arrow,
        label: 'Initial SP',
        value: (skillDetail["levels"][skillLevel]["spData"]["initSp"] as int)
            .toString(),
        color: textColor,
        backgroundColor: contrastColor,
        axis: skillLevel == 0
            ? AxisDirection.left
            : OperatorCalc.valueDifference(
                skillDetail["levels"][skillLevel]["spData"]["initSp"],
                skillDetail["levels"][skillLevel - 1]["spData"]["initSp"],
              ),
      ),
    );

    widgets.add(
      switch ((skillDetail["levels"][skillLevel]["durationType"] as String)) {
        "NONE" => (skillDetail["levels"][skillLevel]["duration"] > 0.0)
            ? DiffChip(
                icon: Icons.timelapse,
                label: 'Duration',
                value: (skillDetail["levels"][skillLevel]["duration"] as double)
                    .toStringAsFixed(3)
                    .replaceFirst(RegExp(r'\.?0*$'), ''),
                color: textColor,
                backgroundColor: contrastColor,
                axis: skillLevel == 0
                    ? AxisDirection.left
                    : OperatorCalc.valueDifference(
                        skillDetail["levels"][skillLevel]["duration"],
                        skillDetail["levels"][skillLevel - 1]["duration"],
                      ),
              )
            : null,
        "AMMO" => ((skillDetail["levels"][skillLevel]["blackboard"] as List)
                    .lastWhere(
                  (i) => ((i as Map)["key"] as String).endsWith("trigger_time"),
                  orElse: () => null,
                ) !=
                null)
            ? DiffChip(
                icon: Icons.stacked_bar_chart,
                label: 'Ammo',
                value:
                    (((skillDetail["levels"][skillLevel]["blackboard"] as List)
                            .lastWhere(
                  (i) => ((i as Map)["key"] as String).endsWith("trigger_time"),
                ) as Map)["value"] as double)
                        .toStringAsFixed(3)
                        .replaceFirst(RegExp(r'\.?0*$'), ''),
                color: textColor,
                backgroundColor: contrastColor,
                axis: skillLevel == 0
                    ? AxisDirection.left
                    : OperatorCalc.valueDifference(
                        ((skillDetail["levels"][skillLevel]["blackboard"]
                                as List)
                            .lastWhere(
                          (i) => ((i as Map)["key"] as String)
                              .endsWith("trigger_time"),
                        ) as Map)["value"],
                        ((skillDetail["levels"][skillLevel - 1]["blackboard"]
                                as List)
                            .lastWhere(
                          (i) => ((i as Map)["key"] as String)
                              .endsWith("trigger_time"),
                        ) as Map)["value"],
                      ),
              )
            : null,
        _ => null,
      },
    );

    return widgets.nullParser();
  }

  List<Widget> metadata(Map skillDetail) {
    List<Widget> widgets = [];

    final Color textColor = Colors.white60;
    final Color contrastColor = Colors.grey[800]!;

    for (Map metadata in skillDetail["levels"][skillLevel]["blackboard"]) {
      int index = (skillDetail["levels"][skillLevel]["blackboard"] as List)
          .indexOf(metadata);

      widgets.add(
        DiffChip(
          label: metadata["key"],
          value: metadata["valueStr"] ??
              (metadata["value"] as double).toStringWithPrecision(),
          color: textColor,
          backgroundColor: contrastColor,
          axis: skillLevel == 0
              ? AxisDirection.left
              : OperatorCalc.valueDifference(
                  skillDetail["levels"][skillLevel]["blackboard"][index]
                      ["value"],
                  skillDetail["levels"][skillLevel - 1]["blackboard"][index]
                      ["value"],
                ),
        ),
      );
    }

    return widgets;
  }

  /// Materiales para subir la skill seleccionada al nivel marcado.
  ///
  /// El selector de niveles va de 0 a 9; el nivel de skill es base 1.
  void _showSkillMaterials() {
    final List<dynamic> skills = widget.operator.skills;
    if (skill >= skills.length) return;

    final Object? raw = skills[skill];
    final Object? mastery = raw is Map ? raw['specializeLevelUpData'] : null;
    final int toLevel = skillLevel + 1;
    final bool accountMode = ref.read(accountModeProvider);
    final MaterialBaseline? baseline = ref
        .read(operatorBaselineSourceProvider)
        .baselineFor(widget.operator.id);
    final String skillId =
        raw is Map && raw['skillId'] is String ? raw['skillId'] as String : '';
    final int accountLevel = baseline?.skillLevelOf(skillId) ?? 1;
    final int fromLevel = (accountMode ? accountLevel : 1).clamp(1, toLevel);

    final MaterialBag bag = skillCost(
      allSkillLvlup: widget.operator.skillLvlMats,
      specializeLevelUpData: mastery is List ? mastery : const <dynamic>[],
      fromLevel: fromLevel,
      toLevel: toLevel,
    );

    showMaterialCostSheet(
      context: context,
      title: fromLevel == toLevel
          ? 'Skill ${skill + 1} · ${_skillTitle(toLevel)}'
          : 'Skill ${skill + 1} · ${_skillTitle(fromLevel)} → '
              '${_skillTitle(toLevel)}',
      bag: bag,
      defaultByStep: !accountMode,
      accountMode: accountMode,
      // Todas las fases de la skill (1→2 … M2→M3), no solo hasta el nivel actual.
      steps: skillSteps(
        allSkillLvlup: widget.operator.skillLvlMats,
        specializeLevelUpData: mastery is List ? mastery : const <dynamic>[],
        fromLevel: 1,
        toLevel: kSkillMaxLevel,
        completedThrough: accountMode ? accountLevel : 1,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: skillDetails,
      builder: (context, snapshot) {
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: Builder(
            builder: (context) {
              if (!snapshot.hasData) {
                return ShimmerLoadingMask(
                  child: Container(
                    margin: const EdgeInsets.only(top: 6.0, bottom: 18.0),
                    decoration: BoxDecoration(
                      color: Colors.black,
                      borderRadius: BorderRadius.circular(8.0),
                    ),
                    width: double.maxFinite,
                    height: 100,
                  ),
                );
              }

              skill = ref.watch(
                operatorContextProvider.select((p) => p.selectedSkill),
              );
              skillLevel = ref
                  .watch(operatorContextProvider.select((p) => p.skillLevel));
              final AccountOperatorProgress? accountProgress =
                  ref.watch(accountOperatorProgressProvider);
              final bool accountMode = ref.watch(accountModeProvider);
              final int minSkillIndex = accountMode
                  ? accountSkillLevelIndex(
                      accountProgress,
                      widget.operator.skills[skill],
                    )
                  : 0;
              if (skillLevel < minSkillIndex) skillLevel = minSkillIndex;
              final tagsAsArknights = ref.watch(styleProvider).tagsAsArknights;
              final showAdvancedData = ref.watch(
                configProvider.select((p) => p.opInfoMenuShowAdvanced),
              );

              Map selectedSkillDetailLv =
                  snapshot.data![skill]["levels"][skillLevel];
              Map selectedSkillDetail = snapshot.data![skill];
              Map selectedSkill = widget.operator.skills[skill];

              return Container(
                padding: const EdgeInsets.all(24.0),
                margin: const EdgeInsets.only(bottom: 20.0),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(12.0),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: List.generate(3, (index) {
                        if (widget.operator.skills.elementAtOrNull(index) !=
                            null) {
                          bool selected = skill == index;

                          return Container(
                            decoration: BoxDecoration(
                              color: selected
                                  ? Theme.of(context)
                                      .colorScheme
                                      .surfaceContainerHighest
                                  : Theme.of(context)
                                      .colorScheme
                                      .surfaceContainerHigh,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(8.0),
                              ),
                            ),
                            child: SizedBox.square(
                              dimension: 128 / 2,
                              child: Stack(
                                children: [
                                  Positioned.fill(
                                    top: -20,
                                    child: Text(
                                      (index + 1).toString(),
                                      textScaler: const TextScaler.linear(5),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Theme.of(context)
                                            .textTheme
                                            .bodyMedium
                                            ?.color
                                            ?.withValues(alpha: 0.1),
                                      ),
                                    ),
                                  ),
                                  Container(
                                    // Explicit size: the box would otherwise collapse (64−2×12=40).
                                    width: 40,
                                    height: 40,
                                    margin: const EdgeInsets.all(12.0),
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                        color: selected
                                            ? Theme.of(context)
                                                .colorScheme
                                                .inverseSurface
                                            : Theme.of(context)
                                                .colorScheme
                                                .inverseSurface
                                                .withValues(alpha: 0.7),
                                        width: 1.0,
                                        strokeAlign:
                                            BorderSide.strokeAlignOutside,
                                      ),
                                      borderRadius: BorderRadius.circular(4.0),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(4.0),
                                      child: StoredCustomImage(
                                        key: ValueKey(
                                          '${snapshot.data![index]["iconId"] ?? snapshot.data![index]["skillId"]}.png',
                                        ),
                                        imageUrl:
                                            '$kSkillRepo/skill_icon_${snapshot.data![index]["iconId"] ?? snapshot.data![index]["skillId"]}.png'
                                                .githubEncode(),
                                        filename:
                                            '${snapshot.data![index]["iconId"] ?? snapshot.data![index]["skillId"]}.png',
                                        type: CacheType.skillIcon,
                                        color: !selected
                                            ? const Color.fromARGB(
                                                255,
                                                134,
                                                134,
                                                134,
                                              )
                                            : null,
                                        colorBlendMode: BlendMode.modulate,
                                      ),
                                    ),
                                  ),
                                  Positioned.fill(
                                    child: Material(
                                      type: MaterialType.transparency,
                                      child: InkWell(
                                        onTap: () {
                                          if (selected) return;
                                          final progress = ref.read(
                                            accountOperatorProgressProvider,
                                          );
                                          final bool accountMode = ref.read(
                                            accountModeProvider,
                                          );
                                          ref
                                              .read(
                                                operatorContextProvider
                                                    .notifier,
                                              )
                                              .update(
                                                (state) => state.copyWith(
                                                  selectedSkill: index,
                                                  skillLevel: accountMode
                                                      ? accountSkillLevelIndex(
                                                          progress,
                                                          widget.operator
                                                              .skills[index],
                                                        )
                                                      : state.skillLevel,
                                                ),
                                              );
                                        },
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        } else {
                          return Container(
                            decoration: BoxDecoration(
                              color: Theme.of(context)
                                  .colorScheme
                                  .surfaceContainer,
                            ),
                            child: const SizedBox.square(dimension: 128 / 2),
                          );
                        }
                      }),
                    ),
                    Container(
                      padding: const EdgeInsets.all(8.0),
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest,
                        borderRadius: BorderRadius.only(
                          bottomLeft: const Radius.circular(8.0),
                          bottomRight: const Radius.circular(8.0),
                          topRight: widget.operator.skills.length < 3
                              ? const Radius.circular(8.0)
                              : Radius.zero,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      selectedSkillDetailLv["name"],
                                      style: TextStyle(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                        fontWeight: FontWeight.w800,
                                      ),
                                      textScaler: TextScaler.linear(
                                        ((18.0 /
                                                    (selectedSkillDetailLv[
                                                            "name"] as String)
                                                        .length
                                                        .toDouble()) -
                                                0.2)
                                            .clamp(1.3, 1.9),
                                      ),
                                    ),
                                    const SizedBox(height: 4.0),
                                    // Wrap, not Row: keeps single-line spacing from
                                    // the chip margins and avoids overflow on narrow
                                    // layouts.
                                    Wrap(
                                      runSpacing: 4.0,
                                      children:
                                          dataWidgets(selectedSkillDetailLv),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(6.0),
                                  border: Border.all(
                                    color:
                                        Theme.of(context).colorScheme.outline,
                                  ),
                                ),
                                width: 90,
                                height: 90,
                                child: Column(
                                  children: [
                                    SliderSelector(
                                      length: (selectedSkillDetail["levels"]
                                              as List)
                                          .length,
                                      minIndex: minSkillIndex,
                                      currentIndex: skillLevel,
                                      onValueChanged: (level) => ref
                                          .read(
                                            operatorContextProvider.notifier,
                                          )
                                          .update(
                                            (state) => state.copyWith(
                                              skillLevel: level,
                                            ),
                                          ),
                                      builder: (index, context) {
                                        String label = (index < 7)
                                            ? (index + 1).toString()
                                            : "M${(index - 6).toString()}";
                                        return (index < 7)
                                            ? Text(
                                                label,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                  shadows: [
                                                    Shadow(
                                                      offset: Offset.zero,
                                                      blurRadius: 1.0,
                                                    ),
                                                  ],
                                                ),
                                                textScaler:
                                                    const TextScaler.linear(2),
                                              )
                                            : Stack(
                                                alignment: Alignment.center,
                                                children: [
                                                  Image.asset(
                                                    'assets/masteries/specialized_${index - 6}_small.png',
                                                  ),
                                                  Text(
                                                    label,
                                                    style: const TextStyle(
                                                      shadows: [
                                                        Shadow(
                                                          offset: Offset.zero,
                                                          blurRadius: 3.0,
                                                        ),
                                                      ],
                                                    ),
                                                    textScaler:
                                                        const TextScaler.linear(
                                                      1.2,
                                                    ),
                                                  ),
                                                ],
                                              );
                                      },
                                    ),
                                    const Text('Skill Level'),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: MaterialCostButton(
                              onPressed: _showSkillMaterials,
                            ),
                          ),
                          const SizedBox(height: 6.0),
                          Wrap(
                            runSpacing: 10.0,
                            spacing: 6.0,
                            children: lilDataWidgets(selectedSkillDetail),
                          ),
                          const SizedBox(height: 6.0),
                          AnimatedSize(
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.ease,
                            child: StyledText(
                              text: (selectedSkillDetailLv["description"]
                                      as String)
                                  .akRichTextParser()
                                  .varParser(
                                    selectedSkillDetailLv["blackboard"],
                                  ),
                              tags: tagsAsArknights,
                              async: true,
                            ),
                          ),
                          AnimatedSize(
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.ease,
                            child: SizedBox(
                              child: showAdvancedData
                                  ? Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 8.0,
                                      ),
                                      child: Wrap(
                                        spacing: 6.0,
                                        runSpacing: 3.0,
                                        children: metadata(selectedSkillDetail),
                                      ),
                                    )
                                  : null,
                            ),
                          ),
                          AnimatedSize(
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.ease,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                if (selectedSkillDetailLv["rangeId"] != null)
                                  Expanded(
                                    child: RangeTile.smol(
                                      selectedSkillDetailLv["rangeId"],
                                    ),
                                  ),
                                if (selectedSkillDetailLv["rangeId"] != null &&
                                    selectedSkill["overrideTokenKey"] != null)
                                  const SizedBox(width: 4.0),
                                if (selectedSkill["overrideTokenKey"] != null)
                                  Expanded(
                                    flex: 2,
                                    child: EntityCard(
                                      entity: Entity.fromId(
                                        id: selectedSkill["overrideTokenKey"],
                                        ref: ref,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}
