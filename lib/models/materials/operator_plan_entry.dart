import 'package:sagahelper/models/operator.dart';

/// Entrada del plan de la calculadora: un operador y hasta dónde construirlo.
///
/// El estado inicial ([fromElite]/[fromLevel]) es hoy siempre el de base; queda
/// separado para que el futuro feature de datos de cuenta pueda rellenar el
/// progreso guardado del operador.
class OperatorPlanEntry {
  const OperatorPlanEntry({
    required this.operatorId,
    required this.fromElite,
    required this.fromLevel,
    required this.toElite,
    required this.toLevel,
    required this.skillLevels,
    required this.moduleStages,
  });

  /// Entrada inicial: operador a élite y nivel máximos, skills y módulos sin subir.
  factory OperatorPlanEntry.initial(Operator operator) {
    final int maxElite = operator.phases.length - 1;
    final Object? maxLevel = operator.phases.isEmpty ? null : operator.phases[maxElite]['maxLevel'];
    return OperatorPlanEntry(
      operatorId: operator.id,
      fromElite: 0,
      fromLevel: 1,
      toElite: maxElite,
      toLevel: maxLevel is num ? maxLevel.toInt() : 1,
      skillLevels: List<int>.filled(operator.skills.length, 1),
      moduleStages: <String, int>{
        for (final String module in operator.modules ?? const <String>[]) module: 0,
      },
    );
  }

  final String operatorId;

  /// Elite y nivel de partida.
  final int fromElite;
  final int fromLevel;

  /// Elite y nivel objetivo.
  final int toElite;
  final int toLevel;

  /// Nivel objetivo de cada skill (1-10).
  final List<int> skillLevels;

  /// Etapa objetivo de cada módulo (0-3).
  final Map<String, int> moduleStages;

  OperatorPlanEntry copyWith({
    int? fromElite,
    int? fromLevel,
    int? toElite,
    int? toLevel,
    List<int>? skillLevels,
    Map<String, int>? moduleStages,
  }) {
    return OperatorPlanEntry(
      operatorId: operatorId,
      fromElite: fromElite ?? this.fromElite,
      fromLevel: fromLevel ?? this.fromLevel,
      toElite: toElite ?? this.toElite,
      toLevel: toLevel ?? this.toLevel,
      skillLevels: skillLevels ?? this.skillLevels,
      moduleStages: moduleStages ?? this.moduleStages,
    );
  }

  /// Acota la entrada a lo que el operador actual admite: élites y niveles
  /// existentes, skills y módulos reales. Un plan guardado por otra versión no
  /// puede hacer fallar la calculadora.
  OperatorPlanEntry normalizedFor(Operator operator) {
    final int maxElite = operator.phases.isEmpty ? 0 : operator.phases.length - 1;
    final int targetElite = toElite.clamp(0, maxElite).toInt();
    final int targetMaxLevel = _maxLevelOf(operator, targetElite);
    final int targetLevel = toLevel.clamp(1, targetMaxLevel).toInt();
    final int startElite = fromElite.clamp(0, targetElite).toInt();
    final int startMaxLevel = startElite == targetElite
        ? targetLevel
        : _maxLevelOf(operator, startElite);
    final int startLevel = fromLevel.clamp(1, startMaxLevel).toInt();

    final List<int> levels = List<int>.generate(
      operator.skills.length,
      (int index) => index < skillLevels.length
          ? skillLevels[index].clamp(1, 10).toInt()
          : 1,
    );

    final Set<String> modules =
        (operator.modules ?? const <String>[]).toSet();
    final Map<String, int> stages = <String, int>{
      for (final String module in modules)
        module: (moduleStages[module] ?? 0).clamp(0, 3).toInt(),
    };

    return OperatorPlanEntry(
      operatorId: operatorId,
      fromElite: startElite,
      fromLevel: startLevel,
      toElite: targetElite,
      toLevel: targetLevel,
      skillLevels: levels,
      moduleStages: stages,
    );
  }

  static int _maxLevelOf(Operator operator, int elite) {
    if (elite < 0 || elite >= operator.phases.length) return 1;
    final Object? phase = operator.phases[elite];
    if (phase is! Map) return 1;
    final Object? maxLevel = phase['maxLevel'];
    return maxLevel is num && maxLevel > 0 ? maxLevel.toInt() : 1;
  }

  Map<String, dynamic> toJson() => {
        'id': operatorId,
        'fromElite': fromElite,
        'fromLevel': fromLevel,
        'toElite': toElite,
        'toLevel': toLevel,
        'skillLevels': skillLevels,
        'moduleStages': moduleStages,
      };

  /// Lee una entrada guardada. Cualquier campo con un tipo o rango inesperado
  /// descarta la entrada entera: el plan nunca debe tumbar el arranque.
  static OperatorPlanEntry? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final Object? id = raw['id'];
    final Object? fromElite = raw['fromElite'];
    final Object? fromLevel = raw['fromLevel'];
    final Object? toElite = raw['toElite'];
    final Object? toLevel = raw['toLevel'];
    final Object? rawSkillLevels = raw['skillLevels'];
    final Object? rawModuleStages = raw['moduleStages'];

    if (id is! String || id.isEmpty) return null;
    if (fromElite is! int || fromLevel is! int || toElite is! int || toLevel is! int) {
      return null;
    }
    if (fromElite < 0 ||
        fromElite > 10 ||
        fromLevel < 1 ||
        fromLevel > 200 ||
        toElite < 0 ||
        toElite > 10 ||
        toLevel < 1 ||
        toLevel > 200) {
      return null;
    }
    if (rawSkillLevels is! List || rawModuleStages is! Map) return null;

    final List<int> skillLevels = <int>[];
    for (final Object? level in rawSkillLevels) {
      if (level is! int || level < 1 || level > 10) return null;
      skillLevels.add(level);
    }

    final Map<String, int> moduleStages = <String, int>{};
    for (final MapEntry<Object?, Object?> module in rawModuleStages.entries) {
      final Object? key = module.key;
      final Object? stage = module.value;
      if (key is! String || key.isEmpty || stage is! int || stage < 0 || stage > 3) {
        return null;
      }
      moduleStages[key] = stage;
    }

    return OperatorPlanEntry(
      operatorId: id,
      fromElite: fromElite,
      fromLevel: fromLevel,
      toElite: toElite,
      toLevel: toLevel,
      skillLevels: skillLevels,
      moduleStages: moduleStages,
    );
  }
}
