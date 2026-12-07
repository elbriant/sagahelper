import 'dart:convert';

import 'package:sagahelper/models/account/account_inventory.dart';
import 'package:sagahelper/models/account/account_operator.dart';
import 'package:sagahelper/models/account/account_player.dart';
import 'package:sagahelper/models/account/account_profile.dart';
import 'package:sagahelper/models/account/account_snapshot.dart';

const int kAccountMaxRawJsonLength = 20 * 1024 * 1024;

/// [inputs][0] es el `user` de `/api/raw/user`; [inputs][1], si existe, es
/// `favor_table.json`. Debe ser top-level para `compute`.
AccountSnapshot parseAccountSnapshot(List<String> inputs) {
  final String rawJson = inputs.isNotEmpty ? inputs[0] : '';
  final String favorJson = inputs.length > 1 ? inputs[1] : '';
  if (rawJson.isEmpty || rawJson.length > kAccountMaxRawJsonLength) {
    return const AccountSnapshot.empty();
  }

  final Object? decoded = _decode(rawJson);
  if (decoded is! Map) return const AccountSnapshot.empty();
  final Object? wrappedUser = decoded['user'];
  final Map<dynamic, dynamic> user = wrappedUser is Map ? wrappedUser : decoded;

  final Map<dynamic, dynamic> status = _asMap(user['status']);
  final AccountProfile profile = _parseProfile(status);
  final List<_FavorFrame> frames = _parseFavorFrames(favorJson);
  final Map<String, AccountOperatorProgress> operators = _parseOperators(
    user['troop'],
    frames,
  );
  final AccountInventory inventory = _parseInventory(
    user['inventory'],
    user['consumable'],
    status,
    profile,
  );
  final Set<String> ownedSkins = _parseOwnedSkins(user['skin']);

  return AccountSnapshot(
    profile: profile,
    operators: Map<String, AccountOperatorProgress>.unmodifiable(operators),
    inventory: inventory,
    ownedSkins: Set<String>.unmodifiable(ownedSkins),
    fetchedAt: DateTime.now().toUtc(),
  );
}

List<AccountPlayer> parseAccountPlayerList(String rawJson) {
  if (rawJson.isEmpty || rawJson.length > kAccountMaxRawJsonLength) {
    return const <AccountPlayer>[];
  }

  final Object? decoded = _decode(rawJson);
  final Object? rawList;
  if (decoded is List) {
    rawList = decoded;
  } else if (decoded is Map) {
    rawList = decoded['friends'] ?? decoded['result'];
  } else {
    rawList = null;
  }
  if (rawList is! List) return const <AccountPlayer>[];

  final List<AccountPlayer> players = <AccountPlayer>[];
  for (final Object? value in rawList) {
    final Map<dynamic, dynamic> player = _asMap(value);
    final String nickName = _text(player['nickName']);
    if (nickName.trim().isEmpty) continue;

    players.add(
      AccountPlayer(
        nickName: nickName,
        nickNumber: _text(player['nickNumber']),
        uid: _text(player['uid']),
        level: _nonNegative(_int(player['level'])),
        resume: _text(player['resume']),
        registerTs: _date(player['registerTs']),
        lastOnlineTime: _date(player['lastOnlineTime']),
        mainStageProgress: _text(player['mainStageProgress']),
        charCnt: _nonNegative(_int(player['charCnt'])),
        skinCnt: _nonNegative(_int(player['skinCnt'])),
        secretary: _text(player['secretary']),
        secretarySkinId: _text(player['secretarySkinId']),
        assistCharList: List<AccountPlayerAssist>.unmodifiable(
          _parseAssistChars(player['assistCharList']),
        ),
      ),
    );
  }
  return players;
}

AccountProfile _parseProfile(Map<dynamic, dynamic> status) {
  return AccountProfile(
    nickName: _text(status['nickName']),
    nickNumber: _text(status['nickNumber']),
    level: _nonNegative(_int(status['level'])),
    exp: _nonNegative(_int(status['exp'])),
    uid: _text(status['uid']),
    serverName: _text(status['serverName']),
    resume: _text(status['resume']),
    registerTs: _date(status['registerTs']),
    lastOnlineTs: _date(status['lastOnlineTs']),
    mainStageProgress: _text(status['mainStageProgress']),
    secretary: _text(status['secretary']),
    secretarySkinId: _text(status['secretarySkinId']),
    gold: _nonNegative(_int(status['gold'])),
    diamondShard: _nonNegative(_int(status['diamondShard'])),
    payDiamond: _nonNegative(_int(status['payDiamond'])),
    freeDiamond: _nonNegative(_int(status['freeDiamond'])),
    socialPoint: _nonNegative(_int(status['socialPoint'])),
    gachaTicket: _nonNegative(_int(status['gachaTicket'])),
    tenGachaTicket: _nonNegative(_int(status['tenGachaTicket'])),
    recruitLicense: _nonNegative(_int(status['recruitLicense'])),
    hggShard: _nonNegative(_int(status['hggShard'])),
    lggShard: _nonNegative(_int(status['lggShard'])),
  );
}

Map<String, AccountOperatorProgress> _parseOperators(
  Object? rawTroop,
  List<_FavorFrame> frames,
) {
  final Map<dynamic, dynamic> troop = _asMap(rawTroop);
  final Map<dynamic, dynamic> chars = _asMap(troop['chars']);
  final Map<String, AccountOperatorProgress> operators =
      <String, AccountOperatorProgress>{};

  for (final MapEntry<dynamic, dynamic> entry in chars.entries) {
    final Map<dynamic, dynamic> char = _asMap(entry.value);
    final String charId = _text(char['charId']).trim();
    if (charId.isEmpty) continue;

    final int mainSkillLvl = _nonNegative(_int(char['mainSkillLvl']));
    final int favorPoint = _nonNegative(_int(char['favorPoint']));
    final List<AccountOperatorSkill> skills = _parseSkills(
      char['skills'],
      mainSkillLvl,
    );
    final Map<String, AccountOperatorModule> modules = _parseModules(
      char['equip'],
    );
    final String skin = _text(char['skin']).isEmpty
        ? _text(char['skinId'])
        : _text(char['skin']);

    operators[charId] = AccountOperatorProgress(
      charId: charId,
      level: _nonNegative(_int(char['level'])),
      evolvePhase: _nonNegative(_int(char['evolvePhase'])),
      potentialRank: _nonNegative(_int(char['potentialRank'])),
      favorPoint: favorPoint,
      mainSkillLvl: mainSkillLvl,
      skills: List<AccountOperatorSkill>.unmodifiable(skills),
      modules: Map<String, AccountOperatorModule>.unmodifiable(modules),
      moduleStages: Map<String, int>.unmodifiable(<String, int>{
        for (final AccountOperatorModule module in modules.values)
          if (!module.locked) module.equipId: module.level,
      }),
      skin: skin,
      trustPercent: frames.isEmpty ? null : _trustPercent(frames, favorPoint),
      obtainedAt: _obtainedAt(char),
    );
  }

  return operators;
}

List<AccountOperatorSkill> _parseSkills(Object? rawSkills, int mainSkillLvl) {
  final List<AccountOperatorSkill> skills = <AccountOperatorSkill>[];
  if (rawSkills is! List) return skills;

  for (final Object? value in rawSkills) {
    final Map<dynamic, dynamic> skill = _asMap(value);
    final String skillId = _text(skill['skillId']).trim();
    if (skillId.isEmpty) continue;

    final int specializeLevel = _nonNegative(_int(skill['specializeLevel']));
    skills.add(
      AccountOperatorSkill(
        skillId: skillId,
        specializeLevel: specializeLevel,
        unlock: _bool(skill['unlock']),
        effectiveLevel: accountEffectiveSkillLevel(
          mainSkillLvl: mainSkillLvl,
          specializeLevel: specializeLevel,
        ),
      ),
    );
  }
  return skills;
}

Map<String, AccountOperatorModule> _parseModules(Object? rawEquip) {
  final Map<dynamic, dynamic> equip = _asMap(rawEquip);
  final Map<String, AccountOperatorModule> modules =
      <String, AccountOperatorModule>{};

  for (final MapEntry<dynamic, dynamic> entry in equip.entries) {
    final String equipId = _text(entry.key).trim();
    if (equipId.isEmpty) continue;

    final Map<dynamic, dynamic> module = _asMap(entry.value);
    modules[equipId] = AccountOperatorModule(
      equipId: equipId,
      level: clampAccountModuleStage(_int(module['level'])),
      locked: _bool(module['locked']),
      hide: _bool(module['hide']),
    );
  }
  return modules;
}

List<AccountPlayerAssist> _parseAssistChars(Object? rawAssists) {
  final List<AccountPlayerAssist> assists = <AccountPlayerAssist>[];
  if (rawAssists is! List) return assists;

  for (final Object? value in rawAssists) {
    final Map<dynamic, dynamic> assist = _asMap(value);
    final String charId = _text(assist['charId']).trim();
    if (charId.isEmpty) continue;

    final int mainSkillLvl = _nonNegative(_int(assist['mainSkillLvl']));
    assists.add(
      AccountPlayerAssist(
        charId: charId,
        level: _nonNegative(_int(assist['level'])),
        evolvePhase: _nonNegative(_int(assist['evolvePhase'])),
        potentialRank: _nonNegative(_int(assist['potentialRank'])),
        mainSkillLvl: mainSkillLvl,
        skills: List<AccountOperatorSkill>.unmodifiable(
          _parseSkills(assist['skills'], mainSkillLvl),
        ),
      ),
    );
  }
  return assists;
}

AccountInventory _parseInventory(
  Object? rawInventory,
  Object? rawConsumable,
  Map<dynamic, dynamic> status,
  AccountProfile profile,
) {
  final Map<dynamic, dynamic> entries = _asMap(rawInventory);
  final Map<String, int> items = <String, int>{};

  for (final MapEntry<dynamic, dynamic> entry in entries.entries) {
    final String itemId = _text(entry.key).trim();
    if (itemId.isEmpty) continue;
    items[itemId] = _nonNegative(_int(entry.value));
  }

  // `consumable` no está en `inventory`: guarda lotes con caducidad.
  for (final MapEntry<dynamic, dynamic> entry
      in _asMap(rawConsumable).entries) {
    final String itemId = _text(entry.key).trim();
    if (itemId.isEmpty) continue;
    int total = 0;
    for (final Object? lot in _asMap(entry.value).values) {
      total += _nonNegative(_int(_asMap(lot)['count']));
    }
    if (total <= 0) continue;
    items[itemId] = (items[itemId] ?? 0) + total;
  }

  final Map<String, int> basicInventory = <String, int>{
    AccountItemId.lmd: profile.gold,
    AccountItemId.originitePrime: profile.payDiamond + profile.freeDiamond,
    AccountItemId.orundum: profile.diamondShard,
    AccountItemId.yellowCert: profile.hggShard,
    AccountItemId.greenCert: profile.lggShard,
    AccountItemId.socialPoint: profile.socialPoint,
    AccountItemId.sanity: _nonNegative(_int(status['ap'])),
    AccountItemId.exp: profile.exp,
    AccountItemId.practiceTicket: _nonNegative(_int(status['practiceTicket'])),
    AccountItemId.recruitLicense: profile.recruitLicense,
  };

  return AccountInventory(
    items: Map<String, int>.unmodifiable(items),
    basicInventory: Map<String, int>.unmodifiable(basicInventory),
  );
}

DateTime? _obtainedAt(Map<dynamic, dynamic> char) {
  final Object? raw = char['gainTime'] ??
      char['gainTs'] ??
      char['obtainedAt'] ??
      char['obtainTime'] ??
      char['acquireTime'];
  return _date(raw);
}

Set<String> _parseOwnedSkins(Object? rawSkin) {
  final Map<dynamic, dynamic> skin = _asMap(rawSkin);
  final Set<String> owned = <String>{};

  void collect(Object? source) {
    for (final MapEntry<dynamic, dynamic> entry in _asMap(source).entries) {
      final String skinId = _text(entry.key).trim();
      if (skinId.isEmpty) continue;
      final Object? value = entry.value;
      final bool isOwned = value == true ||
          (value is num && value > 0) ||
          (value is String && value.isNotEmpty);
      if (isOwned) owned.add(skinId);
    }
  }

  collect(skin['characterSkins']);
  collect(skin['charSkins']);
  collect(skin['skinTs']);
  return owned;
}

List<_FavorFrame> _parseFavorFrames(String rawJson) {
  if (rawJson.isEmpty) return const <_FavorFrame>[];
  final Object? decoded = _decode(rawJson);
  final Object? rawFrames = decoded is Map
      ? decoded['favorFrames'] ?? decoded['favor_frames']
      : decoded;
  if (rawFrames is! List) return const <_FavorFrame>[];

  final List<_FavorFrame> frames = <_FavorFrame>[];
  for (final Object? value in rawFrames) {
    final Map<dynamic, dynamic> frame = _asMap(value);
    final Map<dynamic, dynamic> data = _asMap(frame['data']);
    frames.add(
      _FavorFrame(
        favorPoint: _nonNegative(
          _int(data['favorPoint'] ?? frame['favorPoint']),
        ),
        percent:
            _int(data['percent'] ?? frame['percent']).clamp(0, 200).toInt(),
      ),
    );
  }
  frames.sort(
    (_FavorFrame a, _FavorFrame b) => a.favorPoint.compareTo(b.favorPoint),
  );
  return frames;
}

int? _trustPercent(List<_FavorFrame> frames, int favorPoint) {
  int? percent;
  for (final _FavorFrame frame in frames) {
    if (frame.favorPoint > favorPoint) break;
    percent = frame.percent;
  }
  return percent;
}

Object? _decode(String rawJson) {
  try {
    return jsonDecode(rawJson);
  } catch (_) {
    return null;
  }
}

Map<dynamic, dynamic> _asMap(Object? value) {
  return value is Map ? value : const <dynamic, dynamic>{};
}

String _text(Object? value) {
  if (value is String) return value;
  if (value is num) return value.toString();
  return '';
}

int _int(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim()) ?? 0;
  return 0;
}

int _nonNegative(int value) => value < 0 ? 0 : value;

bool _bool(Object? value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final String normalized = value.trim().toLowerCase();
    return normalized == 'true' || normalized == '1';
  }
  return false;
}

DateTime? _date(Object? value) {
  if (value is String) {
    final int? seconds = int.tryParse(value.trim());
    if (seconds != null) return _dateFromSeconds(seconds);
    return DateTime.tryParse(value)?.toUtc();
  }
  if (value is num) return _dateFromSeconds(value.toInt());
  return null;
}

DateTime? _dateFromSeconds(int seconds) {
  if (seconds <= 0) return null;
  try {
    return DateTime.fromMillisecondsSinceEpoch(
      seconds * Duration.millisecondsPerSecond,
      isUtc: true,
    );
  } catch (_) {
    return null;
  }
}

class _FavorFrame {
  const _FavorFrame({required this.favorPoint, required this.percent});

  final int favorPoint;
  final int percent;
}
