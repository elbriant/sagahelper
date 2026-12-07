import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/components/big_title_text.dart';
import 'package:sagahelper/components/operator_info_page/operator_base_skill.dart';
import 'package:sagahelper/components/operator_info_page/operator_modules.dart';
import 'package:sagahelper/components/operator_info_page/operator_skill.dart';
import 'package:sagahelper/components/operator_info_page/operator_stats.dart';
import 'package:sagahelper/components/operator_info_page/operator_talents.dart';
import 'package:sagahelper/components/operator_info_page/operator_trait_card.dart';
import 'package:sagahelper/core/responsive.dart';
import 'package:sagahelper/models/operator.dart';
import 'package:sagahelper/models/operator_context.dart';
import 'package:sagahelper/models/account/account_operator.dart';
import 'package:sagahelper/providers/account/account_provider.dart';
import 'package:sagahelper/providers/operator_context_provider.dart';
import 'package:flutter/material.dart';

int _initialSkillLevel(AccountOperatorProgress? progress) {
  if (progress == null) return 0;
  for (final AccountOperatorSkill skill in progress.skills) {
    if (skill.unlock) {
      return (skill.effectiveLevel - 1).clamp(0, 9).toInt();
    }
  }
  return 0;
}

double _maxLevelOf(Operator operator, int elite) {
  if (elite < 0 || elite >= operator.phases.length) return 1;
  final Object? maxLevel = operator.phases[elite]['maxLevel'];
  return maxLevel is num && maxLevel > 0 ? maxLevel.toDouble() : 1;
}

/// Combat tab section: title, content and divider flag, with a height weight
/// used to balance sections across columns on wide windows.
class _CombatSection {
  const _CombatSection(
    this.title,
    this.child,
    this.weight, {
    this.dividerAfter = true,
  });

  final String title;
  final Widget child;

  /// Relative height estimate used to balance columns.
  final double weight;

  final bool dividerAfter;
}

class OpinfoArchiveSkill extends ConsumerWidget {
  const OpinfoArchiveSkill(this.operator, {super.key, this.leading});
  final Operator operator;

  /// Bloque opcional a ancho completo antes de las secciones de combate.
  final Widget? leading;

  List<_CombatSection> _sections() => [
        _CombatSection('Trait', TraitCard(operator: operator), 1),
        _CombatSection('Stats', OperatorStats(operator: operator), 2),
        _CombatSection('Talents', OperatorTalents(operator: operator), 2.5),
        if (operator.skills.isNotEmpty)
          _CombatSection('Skills', OperatorSkill(operator: operator), 5),
        if (operator.modules != null)
          _CombatSection('Modules', OperatorModules(operator: operator), 3),
        if (operator.baseSkills.isNotEmpty)
          _CombatSection(
            'RIIC Base Skills',
            OperatorBaseSkill(operator: operator),
            1.5,
            dividerAfter: false,
          ),
      ];

  static Widget _column(
    List<_CombatSection> sections, {
    bool dropTrailingDivider = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < sections.length; i++) ...[
          BigTitleText(title: sections[i].title),
          sections[i].child,
          if (sections[i].dividerAfter &&
              !(dropTrailingDivider && i == sections.length - 1))
            const Divider(),
        ],
      ],
    );
  }

  static List<List<_CombatSection>> _split(List<_CombatSection> sections) {
    final left = <_CombatSection>[];
    final right = <_CombatSection>[];
    double lw = 0, rw = 0;
    for (final s in sections) {
      if (lw <= rw) {
        left.add(s);
        lw += s.weight;
      } else {
        right.add(s);
        rw += s.weight;
      }
    }
    return [left, right];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(accountOperatorProgressProvider);
    final bool accountMode = ref.watch(accountModeProvider);
    final int elite = progress == null
        ? (accountMode ? 0 : operator.phases.length - 1)
        : progress.elite.clamp(0, operator.phases.length - 1).toInt();
    final double maxLv = _maxLevelOf(operator, elite);
    final double initialLevel = progress == null
        ? (accountMode ? 1 : maxLv)
        : progress.level.clamp(1, maxLv.toInt()).toDouble();

    final sections = _sections();
    final double windowW = MediaQuery.sizeOf(context).width;

    final Widget body;
    if (windowW < 600) {
      body = _column(sections);
    } else if (windowW < 1200) {
      body = Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: SizedBox(
            width: double.maxFinite,
            child: _column(sections),
          ),
        ),
      );
    } else {
      final cols = _split(sections);
      body = Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: kWideContentCap),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _column(cols[0], dropTrailingDivider: true)),
              const SizedBox(width: 24),
              Expanded(child: _column(cols[1], dropTrailingDivider: true)),
            ],
          ),
        ),
      );
    }

    return ProviderScope(
      overrides: [
        operatorContextProvider.overrideWithBuild(
          (ref, notifier) => OperatorContext(
            level: initialLevel,
            maxLevel: maxLv,
            elite: elite,
            potential: progress?.potential ?? 0,
            skillLevel: _initialSkillLevel(progress),
          ),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2.0, horizontal: 16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (leading != null) leading!,
            body,
          ],
        ),
      ),
    );
  }
}
