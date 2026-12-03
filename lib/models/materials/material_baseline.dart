/// Estado de partida de un cálculo de materiales.
///
/// En v1 solo se usa para el nivel y la promoción: las skills y los módulos
/// parten de su mínimo (nivel 1 y etapa 0).
class MaterialBaseline {
  const MaterialBaseline({required this.elite, required this.level});

  final int elite;
  final int level;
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
  final int startLevel =
      (baseline?.level ?? 1).clamp(1, startMaxLevel).toInt();
  return MaterialBaseline(elite: startElite, level: startLevel);
}
