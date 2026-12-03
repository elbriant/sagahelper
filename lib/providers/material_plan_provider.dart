import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/models/materials/material_plan.dart';
import 'package:sagahelper/models/materials/material_plan_store.dart';
import 'package:sagahelper/models/materials/operator_plan_entry.dart';
import 'package:sagahelper/models/operator.dart';

final materialPlanStoreProvider = Provider<MaterialPlanStore>((ref) {
  throw UnimplementedError('Override with ProviderScope');
});

/// Plan de la calculadora: una entrada por operador.
final materialPlanProvider =
    NotifierProvider<MaterialPlanNotifier, List<OperatorPlanEntry>>(
  MaterialPlanNotifier.new,
);

class MaterialPlanNotifier extends Notifier<List<OperatorPlanEntry>> {
  @override
  List<OperatorPlanEntry> build() => const <OperatorPlanEntry>[];

  /// Añade un operador al plan. No se añade dos veces.
  void addOperator(Operator operator) {
    if (state.any((OperatorPlanEntry entry) => entry.operatorId == operator.id)) return;
    state = <OperatorPlanEntry>[...state, OperatorPlanEntry.initial(operator)];
  }

  void removeOperator(String operatorId) {
    state = state
        .where((OperatorPlanEntry entry) => entry.operatorId != operatorId)
        .toList();
  }

  void updateOperator(
    String operatorId,
    OperatorPlanEntry Function(OperatorPlanEntry entry) transform,
  ) {
    state = [
      for (final OperatorPlanEntry entry in state)
        entry.operatorId == operatorId ? transform(entry) : entry,
    ];
  }

  void clear() => state = const <OperatorPlanEntry>[];

  bool get isPersistenceAvailable {
    try {
      return ref.read(materialPlanStoreProvider).isAvailable;
    } catch (error) {
      debugPrint('material plan store unavailable: $error');
      return false;
    }
  }

  List<MaterialPlan> savedPlans(String serverKey) {
    try {
      return ref.read(materialPlanStoreProvider).read(serverKey);
    } catch (error) {
      debugPrint('material plans read failed: $error');
      return const <MaterialPlan>[];
    }
  }

  Future<bool> savePlan(String serverKey, String name) async {
    final String trimmed = name.trim();
    if (trimmed.isEmpty) return false;
    try {
      await ref.read(materialPlanStoreProvider).save(
            serverKey,
            MaterialPlan(
              name: trimmed,
              entries: List<OperatorPlanEntry>.of(state),
            ),
          );
      return true;
    } catch (error) {
      debugPrint('material plan save failed: $error');
      return false;
    }
  }

  void loadPlan(MaterialPlan plan) {
    state = List<OperatorPlanEntry>.of(plan.entries);
  }

  Future<bool> deletePlan(String serverKey, String name) async {
    try {
      await ref.read(materialPlanStoreProvider).remove(serverKey, name);
      return true;
    } catch (error) {
      debugPrint('material plan delete failed: $error');
      return false;
    }
  }

  Future<bool> deleteAllPlans(String serverKey) async {
    try {
      await ref.read(materialPlanStoreProvider).removeAll(serverKey);
      return true;
    } catch (error) {
      debugPrint('material plan delete all failed: $error');
      return false;
    }
  }
}
