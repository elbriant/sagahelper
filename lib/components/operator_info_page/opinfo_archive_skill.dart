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
import 'package:sagahelper/providers/operator_context_provider.dart';
import 'package:flutter/material.dart';

/// Sección de la pestaña Combat (Fase R8, responsive-ui.md): título + contenido
/// + flag de divider, con un peso heurístico de alto usado para repartir las
/// secciones en 2 columnas en ventanas anchas.
class _CombatSection {
  const _CombatSection(
    this.title,
    this.child,
    this.weight, {
    this.dividerAfter = true,
  });

  final String title;
  final Widget child;

  /// Estimación de alto relativo (Traits corto → Skills muy alto) para el
  /// reparto equilibrado de columnas.
  final double weight;

  /// El árbol original pone Divider tras Trait/Stats/Talents/Skills/Modules y
  /// no tras RIIC Base Skills (paridad P5: se conserva tal cual en compact).
  final bool dividerAfter;
}

class OpinfoArchiveSkill extends StatelessWidget {
  const OpinfoArchiveSkill(this.operator, {super.key});
  final Operator operator;

  /// Mismas secciones y mismos divisores que el árbol original
  /// (Trait | Stats | Talents | Skills? | Modules? | RIIC?).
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

  /// Columna vertical de secciones (stretch, igual que el original).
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

  /// Reparto de secciones en 2 columnas, greedy por peso (R8): va soltando cada
  /// sección en la columna que pesa menos — deja Skills enfrentado a
  /// Trait/Stats/Talents según lo que haya visible.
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
  Widget build(BuildContext context) {
    final elite = operator.phases.length - 1;
    final maxLv = (operator.phases[elite]["maxLevel"] as int).toDouble();

    final sections = _sections();
    final double windowW = MediaQuery.sizeOf(context).width;

    // Fase R8 (responsive-ui.md): el contenido deja de estirarse a ancho de
    // ventana y pasa a grid informativo en tamaños grandes.
    //   <600      compact → idéntico al original (paridad P5).
    //   600..1199 → columna única centrada, tope 900.
    //   >=1200    → 2 columnas equilibradas, tope 1280 (`kWideContentCap`, Fase R22).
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
          (ref, notifier) => OperatorContext(level: maxLv, maxLevel: maxLv, elite: elite),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2.0, horizontal: 16.0),
        child: body,
      ),
    );
  }
}
