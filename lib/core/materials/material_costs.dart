import 'package:sagahelper/models/materials/material_bag.dart';
import 'package:sagahelper/models/materials/material_baseline.dart';
import 'package:sagahelper/models/materials/material_step.dart';

/// Id del item de LMD en el gamedata. Los costes de tipo `GOLD` se cuentan
/// como moneda y no como material.
const String kLmdItemId = '4001';

/// Primer nivel de maestría de una skill (1-7 son niveles normales).
const int kSkillMasteryStartLevel = 8;

/// Nivel máximo de una skill: 7 normales + 3 maestrías.
const int kSkillMaxLevel = 10;

/// Materiales y LMD para pasar de [fromElite] a [toElite].
///
/// El LMD de promoción no viene en `evolveCost` (que solo trae materiales):
/// sale de `gamedata_const.evolveGoldCost[rareza-1][fase-1]`.
MaterialBag eliteCost({
  required List<dynamic> phases,
  required int rarity,
  required Map<String, dynamic> goldConst,
  required int fromElite,
  required int toElite,
}) {
  _checkEliteRange(phases, fromElite, toElite);

  MaterialBag bag = MaterialBag.empty;
  final List<num> goldRow =
      _rowValues(goldConst, 'evolveGoldCost', _rarityIndex(rarity));

  for (int elite = fromElite + 1; elite <= toElite; elite++) {
    bag = bag + _costsToBag(_phaseField(phases, elite, 'evolveCost'));
    final int gold = _valueAt(goldRow, elite - 1);
    if (gold > 0) bag = bag + MaterialBag(lmd: gold);
  }

  return bag;
}

/// EXP y LMD de nivel de [fromElite]/[fromLevel] a [toElite]/[toLevel].
///
/// Los costes de nivel están indexados por fase de elite (no por rareza) y al
/// promocionar el nivel vuelve a 1, así que el recorrido es por fases.
MaterialBag levelCost({
  required List<dynamic> phases,
  required Map<String, dynamic> goldConst,
  required int fromElite,
  required int fromLevel,
  required int toElite,
  required int toLevel,
}) {
  if (fromElite > toElite) {
    throw ArgumentError('fromElite cannot be greater than toElite');
  }
  if (fromElite == toElite && fromLevel > toLevel) {
    throw ArgumentError('fromLevel cannot be greater than toLevel');
  }

  int exp = 0;
  int lmd = 0;

  for (int elite = fromElite; elite <= toElite; elite++) {
    final int startLevel = elite == fromElite ? fromLevel : 1;
    final int endLevel =
        elite == toElite ? toLevel : _maxLevelOf(phases, elite);
    final List<num> expRow = _rowValues(goldConst, 'characterExpMap', elite);
    final List<num> lmdRow =
        _rowValues(goldConst, 'characterUpgradeCostMap', elite);

    for (int level = startLevel; level < endLevel; level++) {
      exp += _valueAt(expRow, level - 1);
      lmd += _valueAt(lmdRow, level - 1);
    }
  }

  return MaterialBag(lmd: lmd, exp: exp);
}

/// Promoción + nivel: el coste de llegar al estado final desde el inicial.
MaterialBag progressCost({
  required List<dynamic> phases,
  required int rarity,
  required Map<String, dynamic> goldConst,
  required int fromElite,
  required int fromLevel,
  required int toElite,
  required int toLevel,
}) {
  return eliteCost(
        phases: phases,
        rarity: rarity,
        goldConst: goldConst,
        fromElite: fromElite,
        toElite: toElite,
      ) +
      levelCost(
        phases: phases,
        goldConst: goldConst,
        fromElite: fromElite,
        fromLevel: fromLevel,
        toElite: toElite,
        toLevel: toLevel,
      );
}

/// Materiales para subir una skill de [fromLevel] a [toLevel].
///
/// Los niveles 1-7 usan `allSkillLvlup` (la misma lista para todas las skills
/// del operador) y las maestrías usan `specializeLevelUpData` (propia de cada
/// skill).
MaterialBag skillCost({
  required List<dynamic> allSkillLvlup,
  required List<dynamic> specializeLevelUpData,
  required int fromLevel,
  required int toLevel,
}) {
  if (fromLevel < 1 || toLevel > kSkillMaxLevel) {
    throw ArgumentError('Skill level out of range');
  }
  if (fromLevel > toLevel) {
    throw ArgumentError('fromLevel cannot be greater than toLevel');
  }

  MaterialBag bag = MaterialBag.empty;

  for (int level = fromLevel; level < toLevel; level++) {
    final bool isMastery = level + 1 >= kSkillMasteryStartLevel;
    final Object? costs = isMastery
        ? _entryField(
            specializeLevelUpData,
            level - (kSkillMasteryStartLevel - 1),
            'levelUpCost',
          )
        : _entryField(allSkillLvlup, level - 1, 'lvlUpCost');
    bag = bag + _costsToBag(costs);
  }

  return bag;
}

/// Materiales para subir un módulo de [fromStage] a [toStage].
///
/// Las etapas van de 1 a 3 y sus costes están en `itemCost` del módulo. Un
/// módulo sin costes (los `INITIAL`) devuelve una bolsa vacía.
MaterialBag moduleCost({
  required Map<String, dynamic> equipInfo,
  required int fromStage,
  required int toStage,
}) {
  if (fromStage > toStage) {
    throw ArgumentError('fromStage cannot be greater than toStage');
  }

  final Object? itemCost = equipInfo['itemCost'];
  if (itemCost is! Map) return MaterialBag.empty;

  MaterialBag bag = MaterialBag.empty;
  for (int stage = fromStage + 1; stage <= toStage; stage++) {
    bag = bag + _costsToBag(itemCost['$stage']);
  }

  return bag;
}

/// Suma de varias bolsas.
MaterialBag sumBags(Iterable<MaterialBag> bags) {
  MaterialBag total = MaterialBag.empty;
  for (final MaterialBag bag in bags) {
    total = total + bag;
  }
  return total;
}

/// Etiqueta de un nivel de skill: 1-7 normales, 8-10 maestrías (M1-M3).
String skillLevelLabel(int level) {
  return level <= 7 ? '$level' : 'M${level - 7}';
}

/// Pasos de promoción + niveles, intercalados por fase:
/// E0 Lv1→50, E1 (promoción), E1 Lv1→70, E2 (promoción), E2 Lv1→80…
List<MaterialStep> progressSteps({
  required List<dynamic> phases,
  required int rarity,
  required Map<String, dynamic> goldConst,
  required int fromElite,
  required int fromLevel,
  required int toElite,
  required int toLevel,
  MaterialBaseline? baseline,
}) {
  if (phases.isEmpty) return const <MaterialStep>[];
  if (fromElite > toElite) {
    throw ArgumentError('fromElite cannot be greater than toElite');
  }

  final bool hasBaseline = baseline != null && baseline.elite >= fromElite;
  final int baseElite = hasBaseline
      ? baseline.elite.clamp(fromElite, toElite).toInt()
      : fromElite;
  final int baseLevel = hasBaseline
      ? baseline.level.clamp(1, _maxLevelOf(phases, baseElite)).toInt()
      : fromLevel;
  final List<MaterialStep> steps = <MaterialStep>[];

  for (int elite = fromElite; elite <= toElite; elite++) {
    if (elite > fromElite) {
      final bool done = elite <= baseElite;
      steps.add(
        MaterialStep(
          label: 'Elite $elite',
          completed: done,
          bag: done
              ? MaterialBag.empty
              : eliteCost(
                  phases: phases,
                  rarity: rarity,
                  goldConst: goldConst,
                  fromElite: elite - 1,
                  toElite: elite,
                ),
        ),
      );
    }

    final int startLevel = elite == fromElite ? fromLevel : 1;
    final int endLevel =
        elite == toElite ? toLevel : _maxLevelOf(phases, elite);
    if (startLevel >= endLevel) continue;

    if (elite < baseElite) {
      steps.add(
        MaterialStep(
          label: 'E$elite · Lv $startLevel → $endLevel',
          completed: true,
          bag: MaterialBag.empty,
        ),
      );
      continue;
    }

    if (elite == baseElite) {
      final int doneEnd = baseLevel.clamp(startLevel, endLevel).toInt();
      if (doneEnd > startLevel) {
        steps.add(
          MaterialStep(
            label: 'E$elite · Lv $startLevel → $doneEnd',
            completed: true,
            bag: MaterialBag.empty,
          ),
        );
      }
      if (doneEnd >= endLevel) continue;
      steps.add(
        MaterialStep(
          label: 'E$elite · Lv $doneEnd → $endLevel',
          bag: levelCost(
            phases: phases,
            goldConst: goldConst,
            fromElite: elite,
            fromLevel: doneEnd,
            toElite: elite,
            toLevel: endLevel,
          ),
        ),
      );
      continue;
    }

    steps.add(
      MaterialStep(
        label: 'E$elite · Lv $startLevel → $endLevel',
        bag: levelCost(
          phases: phases,
          goldConst: goldConst,
          fromElite: elite,
          fromLevel: startLevel,
          toElite: elite,
          toLevel: endLevel,
        ),
      ),
    );
  }

  return steps;
}

/// Pasos de una skill: una entrada por transición (`1 → 2`, …, `M2 → M3`).
List<MaterialStep> skillSteps({
  required List<dynamic> allSkillLvlup,
  required List<dynamic> specializeLevelUpData,
  required int fromLevel,
  required int toLevel,
  int completedThrough = 1,
}) {
  if (fromLevel < 1 || toLevel > kSkillMaxLevel) {
    throw ArgumentError('Skill level out of range');
  }

  final List<MaterialStep> steps = <MaterialStep>[];
  for (int level = fromLevel; level < toLevel; level++) {
    final bool completed = level + 1 <= completedThrough;
    steps.add(
      MaterialStep(
        label: '${skillLevelLabel(level)} → ${skillLevelLabel(level + 1)}',
        completed: completed,
        bag: completed
            ? MaterialBag.empty
            : skillCost(
                allSkillLvlup: allSkillLvlup,
                specializeLevelUpData: specializeLevelUpData,
                fromLevel: level,
                toLevel: level + 1,
              ),
      ),
    );
  }
  return steps;
}

/// Pasos de un módulo: una entrada por etapa (`Stage 1`, `Stage 2`…).
List<MaterialStep> moduleSteps({
  required Map<String, dynamic> equipInfo,
  required int fromStage,
  required int toStage,
  int completedThrough = 0,
}) {
  final List<MaterialStep> steps = <MaterialStep>[];
  for (int stage = fromStage + 1; stage <= toStage; stage++) {
    final bool completed = stage <= completedThrough;
    steps.add(
      MaterialStep(
        label: 'Stage $stage',
        completed: completed,
        bag: completed
            ? MaterialBag.empty
            : moduleCost(
                equipInfo: equipInfo,
                fromStage: stage - 1,
                toStage: stage,
              ),
      ),
    );
  }
  return steps;
}

MaterialBag _costsToBag(Object? rawCosts) {
  final Map<String, int> items = {};
  int lmd = 0;

  if (rawCosts is List) {
    for (final dynamic cost in rawCosts) {
      if (cost is! Map) continue;
      final Object? id = cost['id'];
      final Object? count = cost['count'];
      if (id is! String || count is! num) continue;
      final int amount = count.toInt();
      if (amount <= 0) continue;
      if (cost['type'] == 'GOLD' || id == kLmdItemId) {
        lmd += amount;
      } else {
        items[id] = (items[id] ?? 0) + amount;
      }
    }
  }

  return MaterialBag(items: items, lmd: lmd);
}

List<num> _rowValues(Map<String, dynamic> table, String key, int index) {
  final Object? rows = table[key];
  if (rows is! List || index < 0 || index >= rows.length) return const [];
  final Object? row = rows[index];
  if (row is! Map) return const [];
  final Object? values = row['arr_values'];
  if (values is! List) return const [];
  return values.whereType<num>().toList();
}

/// Valor de una tabla de costes: `-1` y los huecos valen 0.
int _valueAt(List<num> row, int index) {
  if (index < 0 || index >= row.length) return 0;
  final num value = row[index];
  if (value < 0) return 0;
  return value.toInt();
}

Object? _phaseField(List<dynamic> phases, int elite, String field) {
  if (elite < 0 || elite >= phases.length) return null;
  final Object? phase = phases[elite];
  if (phase is! Map) return null;
  return phase[field];
}

Object? _entryField(List<dynamic> entries, int index, String field) {
  if (index < 0 || index >= entries.length) return null;
  final Object? entry = entries[index];
  if (entry is! Map) return null;
  return entry[field];
}

int _maxLevelOf(List<dynamic> phases, int elite) {
  final Object? value = _phaseField(phases, elite, 'maxLevel');
  return value is num ? value.toInt() : 0;
}

int _rarityIndex(int rarity) {
  if (rarity < 1) throw FormatException('Unknown rarity: $rarity');
  return rarity - 1;
}

void _checkEliteRange(List<dynamic> phases, int fromElite, int toElite) {
  if (fromElite < 0 || toElite < fromElite) {
    throw ArgumentError('Invalid elite range');
  }
  if (toElite >= phases.length) {
    throw ArgumentError('toElite out of range');
  }
}
