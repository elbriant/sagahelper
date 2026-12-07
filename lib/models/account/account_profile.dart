import 'package:flutter/foundation.dart';

@immutable
class AccountProfile {
  const AccountProfile({
    this.nickName = '',
    this.nickNumber = '',
    this.level = 0,
    this.exp = 0,
    this.uid = '',
    this.serverName = '',
    this.resume = '',
    this.registerTs,
    this.lastOnlineTs,
    this.mainStageProgress = '',
    this.secretary = '',
    this.secretarySkinId = '',
    this.gold = 0,
    this.diamondShard = 0,
    this.payDiamond = 0,
    this.freeDiamond = 0,
    this.socialPoint = 0,
    this.gachaTicket = 0,
    this.tenGachaTicket = 0,
    this.recruitLicense = 0,
    this.hggShard = 0,
    this.lggShard = 0,
  });

  final String nickName;
  final String nickNumber;
  final int level;
  final int exp;
  final String uid;
  final String serverName;
  final String resume;
  final DateTime? registerTs;
  final DateTime? lastOnlineTs;
  final String mainStageProgress;
  final String secretary;
  final String secretarySkinId;
  final int gold;
  final int diamondShard;
  final int payDiamond;
  final int freeDiamond;
  final int socialPoint;
  final int gachaTicket;
  final int tenGachaTicket;
  final int recruitLicense;
  final int hggShard;
  final int lggShard;
}
