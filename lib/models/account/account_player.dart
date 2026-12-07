import 'package:flutter/foundation.dart';
import 'package:sagahelper/models/account/account_operator.dart';

@immutable
class AccountPlayerAssist {
  const AccountPlayerAssist({
    required this.charId,
    required this.level,
    required this.evolvePhase,
    required this.potentialRank,
    required this.mainSkillLvl,
    required this.skills,
  });

  final String charId;
  final int level;
  final int evolvePhase;
  final int potentialRank;
  final int mainSkillLvl;
  final List<AccountOperatorSkill> skills;

  int get elite => evolvePhase;

  int get potential => potentialRank;
}

@immutable
class AccountPlayer {
  const AccountPlayer({
    required this.nickName,
    required this.nickNumber,
    required this.uid,
    required this.level,
    required this.resume,
    this.registerTs,
    this.lastOnlineTime,
    required this.mainStageProgress,
    required this.charCnt,
    required this.skinCnt,
    required this.secretary,
    required this.secretarySkinId,
    required this.assistCharList,
  });

  final String nickName;
  final String nickNumber;
  final String uid;
  final int level;
  final String resume;
  final DateTime? registerTs;
  final DateTime? lastOnlineTime;
  final String mainStageProgress;
  final int charCnt;
  final int skinCnt;
  final String secretary;
  final String secretarySkinId;
  final List<AccountPlayerAssist> assistCharList;
}
