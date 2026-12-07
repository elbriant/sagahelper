/// Estado de partida de un cálculo de materiales.
///
/// [elite]/[level] cubren la progresión de nivel; [skillLevels] y
/// [moduleStages] permiten que skills y módulos usen el mismo origen de cuenta.
class MaterialBaseline {
  const MaterialBaseline({
    required this.elite,
    required this.level,
    this.skillLevels = const <String, int>{},
    this.moduleStages = const <String, int>{},
  });

  final int elite;
  final int level;

  /// skillId → nivel efectivo (1..10).
  final Map<String, int> skillLevels;

  /// moduleId → etapa comprada (0..3).
  final Map<String, int> moduleStages;

  int skillLevelOf(String skillId) => skillLevels[skillId] ?? 1;

  int moduleStageOf(String moduleId) => moduleStages[moduleId] ?? 0;
}

/// Acota el estado de partida al objetivo actual: nunca por delante de la
/// élite/nivel seleccionados. [maxLevelOf] devuelve el nivel máximo de una
/// élite del operador, porque el nivel de partida pertenece a su propia élite.
MaterialBaseline clampedBaseline({
  required MaterialBaseline? baseline,
  required int toElite,
  required int toLevel,
  required int Function(int elite) maxLevelOf,
}) {
  final int targetElite = toElite < 0 ? 0 : toElite;
  final int targetLevel = toLevel < 1 ? 1 : toLevel;
  final int startElite = (baseline?.elite ?? 0).clamp(0, targetElite).toInt();
  final int startMaxLevel = startElite == targetElite
      ? (targetLevel < maxLevelOf(startElite)
          ? targetLevel
          : maxLevelOf(startElite))
      : maxLevelOf(startElite);
  final int startLevel = (baseline?.level ?? 1).clamp(1, startMaxLevel).toInt();
  return MaterialBaseline(elite: startElite, level: startLevel);
}
