import 'package:sagahelper/models/account/account_inventory.dart';
import 'package:sagahelper/models/account/account_operator.dart';
import 'package:sagahelper/models/account/account_profile.dart';
import 'package:sagahelper/models/account/account_snapshot.dart';

/// Serializa el snapshot para la caché local. El formato es interno: cualquier
/// cambio debe ser tolerante a mapas viejos o incompletos.
Map<String, dynamic> accountSnapshotToJson(AccountSnapshot snapshot) {
  return <String, dynamic>{
    'profile': _profileToJson(snapshot.profile),
    'operators': <String, dynamic>{
      for (final MapEntry<String, AccountOperatorProgress> entry
          in snapshot.operators.entries)
        entry.key: _operatorToJson(entry.value),
    },
    'inventory': <String, dynamic>{
      'items': snapshot.inventory.items,
      'basicInventory': snapshot.inventory.basicInventory,
    },
    'ownedSkins': snapshot.ownedSkins.toList(growable: false),
    'fetchedAt': snapshot.fetchedAt?.microsecondsSinceEpoch,
  };
}

AccountSnapshot? accountSnapshotFromJson(Object? raw) {
  if (raw is! Map) return null;
  final Map<dynamic, dynamic> map = raw;
  final Object? profileRaw = map['profile'];
  if (profileRaw is! Map) return null;
  final Object? operatorsRaw = map['operators'];
  if (operatorsRaw is! Map) return null;

  final Map<String, AccountOperatorProgress> operators =
      <String, AccountOperatorProgress>{};
  for (final MapEntry<dynamic, dynamic> entry in operatorsRaw.entries) {
    final String id = entry.key is String ? entry.key as String : '';
    final AccountOperatorProgress? progress = _operatorFromJson(
      id,
      entry.value,
    );
    if (progress != null) operators[id] = progress;
  }

  return AccountSnapshot(
    profile: _profileFromJson(profileRaw),
    operators: Map<String, AccountOperatorProgress>.unmodifiable(operators),
    inventory: _inventoryFromJson(map['inventory']),
    ownedSkins: _stringSet(map['ownedSkins']),
    fetchedAt: _date(map['fetchedAt']),
  );
}

Map<String, dynamic> _profileToJson(AccountProfile profile) {
  return <String, dynamic>{
    'nickName': profile.nickName,
    'nickNumber': profile.nickNumber,
    'level': profile.level,
    'exp': profile.exp,
    'uid': profile.uid,
    'serverName': profile.serverName,
    'resume': profile.resume,
    'registerTs': profile.registerTs?.microsecondsSinceEpoch,
    'lastOnlineTs': profile.lastOnlineTs?.microsecondsSinceEpoch,
    'mainStageProgress': profile.mainStageProgress,
    'secretary': profile.secretary,
    'secretarySkinId': profile.secretarySkinId,
    'gold': profile.gold,
    'diamondShard': profile.diamondShard,
    'payDiamond': profile.payDiamond,
    'freeDiamond': profile.freeDiamond,
    'socialPoint': profile.socialPoint,
    'gachaTicket': profile.gachaTicket,
    'tenGachaTicket': profile.tenGachaTicket,
    'recruitLicense': profile.recruitLicense,
    'hggShard': profile.hggShard,
    'lggShard': profile.lggShard,
  };
}

AccountProfile _profileFromJson(Object? raw) {
  final Map<dynamic, dynamic> map =
      raw is Map ? raw : const <dynamic, dynamic>{};
  return AccountProfile(
    nickName: _string(map['nickName']),
    nickNumber: _string(map['nickNumber']),
    level: _int(map['level']),
    exp: _int(map['exp']),
    uid: _string(map['uid']),
    serverName: _string(map['serverName']),
    resume: _string(map['resume']),
    registerTs: _date(map['registerTs']),
    lastOnlineTs: _date(map['lastOnlineTs']),
    mainStageProgress: _string(map['mainStageProgress']),
    secretary: _string(map['secretary']),
    secretarySkinId: _string(map['secretarySkinId']),
    gold: _int(map['gold']),
    diamondShard: _int(map['diamondShard']),
    payDiamond: _int(map['payDiamond']),
    freeDiamond: _int(map['freeDiamond']),
    socialPoint: _int(map['socialPoint']),
    gachaTicket: _int(map['gachaTicket']),
    tenGachaTicket: _int(map['tenGachaTicket']),
    recruitLicense: _int(map['recruitLicense']),
    hggShard: _int(map['hggShard']),
    lggShard: _int(map['lggShard']),
  );
}

Map<String, dynamic> _operatorToJson(AccountOperatorProgress progress) {
  return <String, dynamic>{
    'charId': progress.charId,
    'level': progress.level,
    'evolvePhase': progress.evolvePhase,
    'potentialRank': progress.potentialRank,
    'favorPoint': progress.favorPoint,
    'mainSkillLvl': progress.mainSkillLvl,
    'trustPercent': progress.trustPercent,
    'skin': progress.skin,
    'obtainedAt': progress.obtainedAt?.microsecondsSinceEpoch,
    'skills': <Map<String, dynamic>>[
      for (final AccountOperatorSkill skill in progress.skills)
        <String, dynamic>{
          'skillId': skill.skillId,
          'specializeLevel': skill.specializeLevel,
          'unlock': skill.unlock,
          'effectiveLevel': skill.effectiveLevel,
        },
    ],
    'modules': <String, dynamic>{
      for (final MapEntry<String, AccountOperatorModule> entry
          in progress.modules.entries)
        entry.key: <String, dynamic>{
          'equipId': entry.value.equipId,
          'level': entry.value.level,
          'locked': entry.value.locked,
          'hide': entry.value.hide,
        },
    },
    'moduleStages': progress.moduleStages,
  };
}

AccountOperatorProgress? _operatorFromJson(String charId, Object? raw) {
  if (charId.isEmpty || raw is! Map) return null;
  final Map<dynamic, dynamic> map = raw;
  final List<AccountOperatorSkill> skills = <AccountOperatorSkill>[];
  final Object? skillsRaw = map['skills'];
  if (skillsRaw is List) {
    for (final Object? value in skillsRaw) {
      if (value is! Map) continue;
      final String skillId = _string(value['skillId']);
      if (skillId.isEmpty) continue;
      skills.add(
        AccountOperatorSkill(
          skillId: skillId,
          specializeLevel: _int(value['specializeLevel']),
          unlock: value['unlock'] == true,
          effectiveLevel: _int(value['effectiveLevel']).clamp(1, 10).toInt(),
        ),
      );
    }
  }

  final Map<String, AccountOperatorModule> modules =
      <String, AccountOperatorModule>{};
  final Object? modulesRaw = map['modules'];
  if (modulesRaw is Map) {
    for (final MapEntry<dynamic, dynamic> entry in modulesRaw.entries) {
      final String id = _string(entry.key);
      if (id.isEmpty || entry.value is! Map) continue;
      final Map<dynamic, dynamic> module = entry.value;
      modules[id] = AccountOperatorModule(
        equipId: id,
        level: _int(module['level']).clamp(0, 3).toInt(),
        locked: module['locked'] == true,
        hide: module['hide'] == true,
      );
    }
  }

  return AccountOperatorProgress(
    charId: charId,
    level: _int(map['level']),
    evolvePhase: _int(map['evolvePhase']).clamp(0, 2).toInt(),
    potentialRank: _int(map['potentialRank']).clamp(0, 5).toInt(),
    favorPoint: _int(map['favorPoint']),
    mainSkillLvl: _int(map['mainSkillLvl']).clamp(1, 10).toInt(),
    skills: List<AccountOperatorSkill>.unmodifiable(skills),
    modules: Map<String, AccountOperatorModule>.unmodifiable(modules),
    moduleStages: _intMap(map['moduleStages']),
    skin: _string(map['skin']),
    trustPercent: _intOrNull(map['trustPercent']),
    obtainedAt: _date(map['obtainedAt']),
  );
}

AccountInventory _inventoryFromJson(Object? raw) {
  final Map<dynamic, dynamic> map =
      raw is Map ? raw : const <dynamic, dynamic>{};
  return AccountInventory(
    items: _intMap(map['items']),
    basicInventory: _intMap(map['basicInventory']),
  );
}

Map<String, int> _intMap(Object? raw) {
  if (raw is! Map) return const <String, int>{};
  return <String, int>{
    for (final MapEntry<dynamic, dynamic> entry in raw.entries)
      if (_string(entry.key).isNotEmpty) _string(entry.key): _int(entry.value),
  };
}

Set<String> _stringSet(Object? raw) {
  if (raw is! List) return const <String>{};
  return <String>{
    for (final Object? value in raw)
      if (value is String && value.isNotEmpty) value,
  };
}

String _string(Object? value) => value is String ? value : '';

int _int(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return 0;
}

int? _intOrNull(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return null;
}

DateTime? _date(Object? value) {
  if (value is! num) return null;
  return DateTime.fromMicrosecondsSinceEpoch(value.toInt(), isUtc: true);
}
