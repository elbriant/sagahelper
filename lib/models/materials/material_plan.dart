import 'package:sagahelper/models/materials/operator_plan_entry.dart';

/// Plan de materiales guardado con nombre.
class MaterialPlan {
  const MaterialPlan({required this.name, required this.entries});

  final String name;
  final List<OperatorPlanEntry> entries;

  Map<String, dynamic> toJson() => {
        'name': name,
        'entries': entries.map((OperatorPlanEntry entry) => entry.toJson()).toList(),
      };

  /// Lee un plan guardado. Un nombre vacío o una lista de entradas corrupta
  /// descarta el plan; las entradas sueltas inválidas se ignoran.
  static MaterialPlan? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final Object? rawName = raw['name'];
    final Object? rawEntries = raw['entries'];
    if (rawName is! String || rawEntries is! List) return null;

    final String name = rawName.trim();
    if (name.isEmpty) return null;

    final List<OperatorPlanEntry> entries = <OperatorPlanEntry>[];
    for (final Object? item in rawEntries) {
      final OperatorPlanEntry? entry = OperatorPlanEntry.fromJson(item);
      if (entry != null) entries.add(entry);
    }
    if (rawEntries.isNotEmpty && entries.isEmpty) return null;

    return MaterialPlan(name: name, entries: entries);
  }
}

/// Lee la lista guardada de un servidor, descartando valores corruptos y
/// quedándose con el último plan de cada nombre.
List<MaterialPlan> parseMaterialPlans(Object? raw) {
  if (raw is! List) return const <MaterialPlan>[];

  final Map<String, MaterialPlan> byName = <String, MaterialPlan>{};
  for (final Object? item in raw) {
    final MaterialPlan? plan = MaterialPlan.fromJson(item);
    if (plan != null) byName[plan.name] = plan;
  }
  return byName.values.toList();
}
