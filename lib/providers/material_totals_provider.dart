import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/core/materials/material_costs.dart';
import 'package:sagahelper/models/cache_data.dart';
import 'package:sagahelper/models/materials/material_bag.dart';
import 'package:sagahelper/models/materials/operator_plan_entry.dart';
import 'package:sagahelper/models/operator.dart';
import 'package:sagahelper/providers/cache_provider.dart';
import 'package:sagahelper/providers/material_plan_provider.dart';
import 'package:sagahelper/providers/operator_list_provider.dart';

/// Totales del plan de la calculadora.
@immutable
class MaterialTotals {
  const MaterialTotals({required this.bag, required this.perOperator});

  static const MaterialTotals empty = MaterialTotals(
    bag: MaterialBag.empty,
    perOperator: <String, MaterialBag>{},
  );

  /// Suma de todos los operadores del plan.
  final MaterialBag bag;

  /// Costes de cada operador, por id.
  final Map<String, MaterialBag> perOperator;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MaterialTotals &&
          bag == other.bag &&
          mapEquals(perOperator, other.perOperator);

  @override
  int get hashCode => Object.hash(
        bag,
        Object.hashAllUnordered(
          perOperator.entries.map(
            (MapEntry<String, MaterialBag> entry) =>
                Object.hash(entry.key, entry.value),
          ),
        ),
      );
}

/// Materiales de una entrada del plan (promoción + nivel + skills + módulos).
MaterialBag planEntryMaterials({
  required Operator operator,
  required OperatorPlanEntry entry,
  required Map<String, dynamic> goldConst,
  required Map<String, dynamic> equipDict,
}) {
  if (operator.phases.isEmpty) return MaterialBag.empty;

  final OperatorPlanEntry normalized = entry.normalizedFor(operator);

  MaterialBag bag = progressCost(
    phases: operator.phases,
    rarity: operator.rarity,
    goldConst: goldConst,
    fromElite: normalized.fromElite,
    fromLevel: normalized.fromLevel,
    toElite: normalized.toElite,
    toLevel: normalized.toLevel,
  );

  final List<dynamic> skills = operator.skills;
  for (int index = 0; index < skills.length && index < normalized.skillLevels.length; index++) {
    final int toLevel = normalized.skillLevels[index];
    if (toLevel <= 1) continue;
    final Object? raw = skills[index];
    final Object? mastery = raw is Map ? raw['specializeLevelUpData'] : null;
    bag = bag + skillCost(
      allSkillLvlup: operator.skillLvlMats,
      specializeLevelUpData: mastery is List ? mastery : const <dynamic>[],
      fromLevel: 1,
      toLevel: toLevel,
    );
  }

  for (final MapEntry<String, int> module in normalized.moduleStages.entries) {
    if (module.value <= 0) continue;
    final Object? equipInfo = equipDict[module.key];
    if (equipInfo is! Map<String, dynamic>) continue;
    bag = bag + moduleCost(
      equipInfo: equipInfo,
      fromStage: 0,
      toStage: module.value,
    );
  }

  return bag;
}

/// Totales del plan actual.
final materialTotalsProvider = Provider<MaterialTotals>((ref) {
  final List<OperatorPlanEntry> plan = ref.watch(materialPlanProvider);
  if (plan.isEmpty) return MaterialTotals.empty;

  final List<Operator> operators =
      ref.watch(operatorListProvider).asData?.value ?? const <Operator>[];
  final CacheData cache = ref.watch(cacheProvider);
  final Map<String, dynamic> goldConst =
      cache.cachedGamedataConst ?? const <String, dynamic>{};
  final Object? rawEquipDict = cache.cachedModInfoTable?['equipDict'];
  final Map<String, dynamic> equipDict =
      rawEquipDict is Map ? rawEquipDict.cast<String, dynamic>() : const <String, dynamic>{};

  final Map<String, MaterialBag> perOperator = <String, MaterialBag>{};
  MaterialBag total = MaterialBag.empty;

  for (final OperatorPlanEntry entry in plan) {
    Operator? operator;
    for (final Operator candidate in operators) {
      if (candidate.id == entry.operatorId) {
        operator = candidate;
        break;
      }
    }
    if (operator == null) continue;

    final MaterialBag bag = planEntryMaterials(
      operator: operator,
      entry: entry,
      goldConst: goldConst,
      equipDict: equipDict,
    );
    perOperator[entry.operatorId] = bag;
    total = total + bag;
  }

  return MaterialTotals(bag: total, perOperator: perOperator);
});
