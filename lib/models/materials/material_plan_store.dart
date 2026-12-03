import 'package:hive_ce/hive.dart';
import 'package:sagahelper/models/materials/material_plan.dart';
import 'package:sagahelper/models/materials/operator_plan_entry.dart';

/// Guarda los planes de materiales por servidor.
///
/// Box propia (no `config`): no es configuración, es contenido del usuario.
class MaterialPlanStore {
  static const String boxName = 'material_plans';

  Box<dynamic>? _box;
  final Map<String, List<MaterialPlan>> _memory = <String, List<MaterialPlan>>{};

  bool get isAvailable => _box != null;

  Future<void> init() async {
    try {
      _box = await Hive.openBox<dynamic>(boxName);
    } catch (_) {
      // La persistencia es auxiliar: si Hive/IndexedDB no está disponible se
      // conservan los planes en memoria durante la sesión.
      _box = null;
    }
  }

  List<MaterialPlan> read(String serverKey) {
    final Box<dynamic>? box = _box;
    if (box == null) {
      return List<MaterialPlan>.of(
        _memory[serverKey] ?? const <MaterialPlan>[],
      );
    }
    return parseMaterialPlans(box.get(serverKey));
  }

  Future<void> save(String serverKey, MaterialPlan plan) async {
    final String name = plan.name.trim();
    if (name.isEmpty) {
      throw ArgumentError.value(plan.name, 'plan.name', 'must not be empty');
    }

    final List<MaterialPlan> plans = List<MaterialPlan>.of(read(serverKey));
    final int index = plans.indexWhere((MaterialPlan saved) => saved.name == name);
    final MaterialPlan normalized = MaterialPlan(
      name: name,
      entries: List<OperatorPlanEntry>.of(plan.entries),
    );
    if (index >= 0) {
      plans[index] = normalized;
    } else {
      plans.add(normalized);
    }
    await _write(serverKey, plans);
  }

  Future<void> remove(String serverKey, String name) async {
    final List<MaterialPlan> plans = read(serverKey)
        .where((MaterialPlan saved) => saved.name != name)
        .toList();
    await _write(serverKey, plans);
  }

  Future<void> removeAll(String serverKey) async {
    final Box<dynamic>? box = _box;
    if (box == null) {
      _memory.remove(serverKey);
      return;
    }
    await box.delete(serverKey);
  }

  Future<void> _write(String serverKey, List<MaterialPlan> plans) async {
    final Box<dynamic>? box = _box;
    if (box == null) {
      _memory[serverKey] = List<MaterialPlan>.of(plans);
      return;
    }
    if (plans.isEmpty) {
      await box.delete(serverKey);
      return;
    }
    await box.put(
      serverKey,
      plans.map((MaterialPlan saved) => saved.toJson()).toList(),
    );
  }
}
