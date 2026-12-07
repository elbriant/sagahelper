import 'package:flutter/foundation.dart';

const int kAccountMaxSkillLevel = 10;
const int kAccountMaxModuleStage = 3;

int accountEffectiveSkillLevel({
  required int mainSkillLvl,
  required int specializeLevel,
}) {
  return (mainSkillLvl + specializeLevel)
      .clamp(1, kAccountMaxSkillLevel)
      .toInt();
}

int clampAccountModuleStage(int level) {
  return level.clamp(0, kAccountMaxModuleStage).toInt();
}

/// `level` del raw de cuenta es 1..3 (etapas compradas); la UI usa índice
/// 0..N-1.
int accountModuleStageIndex(int purchasedLevel, int maxStage) {
  if (purchasedLevel <= 0) return 0;
  return (purchasedLevel - 1).clamp(0, maxStage).toInt();
}

@immutable
class AccountOperatorSkill {
  const AccountOperatorSkill({
    required this.skillId,
    required this.specializeLevel,
    required this.unlock,
    required this.effectiveLevel,
  });

  final String skillId;
  final int specializeLevel;
  final bool unlock;
  final int effectiveLevel;
}

@immutable
class AccountOperatorModule {
  const AccountOperatorModule({
    required this.equipId,
    required this.level,
    required this.locked,
    required this.hide,
  });

  final String equipId;
  final int level;
  final bool locked;
  final bool hide;
}

@immutable
class AccountOperatorProgress {
  const AccountOperatorProgress({
    required this.charId,
    required this.level,
    required this.evolvePhase,
    required this.potentialRank,
    required this.favorPoint,
    required this.mainSkillLvl,
    required this.skills,
    required this.modules,
    required this.moduleStages,
    required this.skin,
    this.trustPercent,
    this.obtainedAt,
  });

  final String charId;
  final int level;
  final int evolvePhase;
  final int potentialRank;
  final int favorPoint;
  final int mainSkillLvl;
  final List<AccountOperatorSkill> skills;
  final Map<String, AccountOperatorModule> modules;
  final Map<String, int> moduleStages;
  final String skin;
  final int? trustPercent;

  /// Momento en que el operador se obtuvo, si el raw de la cuenta lo expone.
  final DateTime? obtainedAt;

  int get elite => evolvePhase;

  int get potential => potentialRank;

  List<int> get skillLevels {
    return <int>[
      for (final AccountOperatorSkill skill in skills)
        if (skill.unlock) skill.effectiveLevel,
    ];
  }

  int effectiveSkillLevel(int specializeLevel) {
    return accountEffectiveSkillLevel(
      mainSkillLvl: mainSkillLvl,
      specializeLevel: specializeLevel,
    );
  }
}
