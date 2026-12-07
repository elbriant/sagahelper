import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:sagahelper/core/account/account_parser.dart';
import 'package:sagahelper/core/account/account_supported_servers.dart';
import 'package:sagahelper/models/account/account_inventory.dart';
import 'package:sagahelper/models/account/account_operator.dart';
import 'package:sagahelper/models/account/account_player.dart';
import 'package:sagahelper/models/account/account_profile.dart';
import 'package:sagahelper/models/account/account_server.dart';
import 'package:sagahelper/models/account/account_session.dart';
import 'package:sagahelper/models/account/account_snapshot.dart';
import 'package:sagahelper/models/account/account_store.dart';
import 'package:sagahelper/providers/server_provider.dart' show Server;

const String _fixturesPath = 'test/fixtures/account';

String _readFixture(String name) {
  return File('$_fixturesPath/$name').readAsStringSync();
}

void main() {
  late String rawFixture;
  late String favorFixture;
  late String searchFixture;

  setUpAll(() {
    rawFixture = _readFixture('account_raw_sample.json');
    favorFixture = _readFixture('favor_table_sample.json');
    searchFixture = _readFixture('search_sample.json');
  });

  group('parseAccountSnapshot', () {
    test('parses profile, roster, trust and inventory', () {
      final AccountSnapshot snapshot = parseAccountSnapshot(
        <String>[rawFixture, favorFixture],
      );

      expect(snapshot.profile.nickName, 'FixtureDoc');
      expect(snapshot.profile.nickNumber, '1234');
      expect(snapshot.profile.level, 87);
      expect(snapshot.profile.exp, 12345);
      expect(snapshot.profile.uid, '998877');
      expect(snapshot.profile.serverName, 'Terra');
      expect(snapshot.profile.resume, 'Test bio');
      expect(snapshot.profile.mainStageProgress, 'main_04-01');
      expect(snapshot.profile.secretary, 'char_103_angel');
      expect(snapshot.profile.secretarySkinId, 'char_103_angel#2');
      expect(snapshot.profile.gold, 1234567);
      expect(snapshot.profile.diamondShard, 4200);
      expect(snapshot.profile.payDiamond, 5);
      expect(snapshot.profile.freeDiamond, 7);
      expect(snapshot.profile.socialPoint, 300);
      expect(snapshot.profile.gachaTicket, 2);
      expect(snapshot.profile.tenGachaTicket, 1);
      expect(snapshot.profile.recruitLicense, 10);
      expect(snapshot.profile.hggShard, 11);
      expect(snapshot.profile.lggShard, 22);
      expect(
        snapshot.profile.registerTs,
        DateTime.fromMillisecondsSinceEpoch(
          1579765456 * Duration.millisecondsPerSecond,
          isUtc: true,
        ),
      );
      expect(
        snapshot.profile.lastOnlineTs,
        DateTime.fromMillisecondsSinceEpoch(
          1600000000 * Duration.millisecondsPerSecond,
          isUtc: true,
        ),
      );

      expect(snapshot.operatorCount, 2);
      final AccountOperatorProgress angel =
          snapshot.operators['char_103_angel']!;
      expect(angel.level, 20);
      expect(angel.elite, 2);
      expect(angel.potential, 1);
      expect(angel.mainSkillLvl, 7);
      expect(angel.skin, 'char_103_angel#2');
      expect(
        angel.obtainedAt,
        DateTime.fromMillisecondsSinceEpoch(
          1579765456 * Duration.millisecondsPerSecond,
          isUtc: true,
        ),
      );
      expect(snapshot.ownedSkins.contains('char_103_angel#2'), isTrue);
      expect(snapshot.ownedSkins.contains('char_103_angel#3'), isFalse);
      expect(snapshot.ownedSkins.contains('char_103_angel@wild#1'), isTrue);
      expect(snapshot.ownedSkins.contains('char_002_amiya@kfc#1'), isTrue);
      expect(snapshot.ownedSkins.contains('char_2025_shu@test#1'), isTrue);
      expect(snapshot.inventory.items['3002'], 5);
      expect(angel.skills, hasLength(3));
      expect(
        angel.skills.map((AccountOperatorSkill skill) => skill.effectiveLevel),
        <int>[7, 8, 10],
      );
      expect(angel.skillLevels, <int>[7, 8, 10]);
      expect(
        angel.moduleStages,
        <String, int>{'uniequip_001_angel': 3},
      );
      expect(angel.modules['uniequip_002_angel']?.locked, isTrue);
      expect(angel.moduleStages.containsKey('uniequip_002_angel'), isFalse);
      expect(angel.trustPercent, 50);

      final AccountOperatorProgress amiya =
          snapshot.operators['char_002_amiya']!;
      expect(amiya.skills.single.effectiveLevel, 10);
      expect(amiya.effectiveSkillLevel(3), 10);
      expect(amiya.trustPercent, 200);

      final AccountInventory inventory = snapshot.inventory;
      expect(inventory.items['3001'], 5);
      expect(inventory.items['30011'], 12);
      expect(inventory.items['3251'], 3);
      expect(inventory.countOf('missing'), 0);
      expect(inventory.lmd, 1234567);
      expect(inventory.availableExp, 12345);
      expect(inventory.countOf(AccountItemId.lmd), 1234567);
      expect(inventory.countOf(AccountItemId.originitePrime), 12);
      expect(inventory.countOf(AccountItemId.orundum), 4200);
      expect(inventory.countOf(AccountItemId.yellowCert), 11);
      expect(inventory.countOf(AccountItemId.greenCert), 22);
      expect(inventory.countOf(AccountItemId.socialPoint), 300);
      expect(inventory.countOf(AccountItemId.sanity), 100);
      expect(inventory.countOf(AccountItemId.exp), 12345);
      expect(inventory.countOf(AccountItemId.practiceTicket), 3);
      expect(inventory.countOf(AccountItemId.recruitLicense), 10);
    });

    test('accepts the user object without the wrapper', () {
      final Map<String, dynamic> wrapped =
          jsonDecode(rawFixture) as Map<String, dynamic>;
      final Map<String, dynamic> direct =
          wrapped['user'] as Map<String, dynamic>;

      final AccountSnapshot snapshot = parseAccountSnapshot(
        <String>[jsonEncode(direct), favorFixture],
      );

      expect(snapshot.profile.nickName, 'FixtureDoc');
      expect(snapshot.operatorCount, 2);
    });

    test('reads snake_case favor frames and leaves trust empty without table',
        () {
      final Map<String, dynamic> favor =
          jsonDecode(favorFixture) as Map<String, dynamic>;
      final String snake = jsonEncode(<String, Object?>{
        'favor_frames': favor['favorFrames'],
      });

      final AccountSnapshot withSnake = parseAccountSnapshot(
        <String>[rawFixture, snake],
      );
      expect(withSnake.operators['char_103_angel']?.trustPercent, 50);

      final AccountSnapshot withoutTable = parseAccountSnapshot(
        <String>[rawFixture, ''],
      );
      expect(withoutTable.operators['char_103_angel']?.trustPercent, isNull);
    });

    test('discards corrupt entries without throwing', () {
      final String corrupt = jsonEncode(<String, Object?>{
        'user': <String, Object?>{
          'status': <String, Object?>{
            'nickName': 'Broken',
            'level': 'not-a-number',
          },
          'troop': <String, Object?>{
            'chars': <String, Object?>{
              'missing-id': <String, Object?>{'level': 3},
              'null-entry': null,
              'valid': <String, Object?>{
                'charId': 'char_valid',
                'level': 5,
                'favorPoint': -10,
                'mainSkillLvl': 2,
                'skills': 'not-a-list',
                'equip': 'not-a-map',
              },
            },
          },
          'inventory': <String, Object?>{
            '3001': 'bad',
            '30011': -4,
          },
        },
      });

      final AccountSnapshot snapshot = parseAccountSnapshot(
        <String>[corrupt, '{"favorFrames":"bad"}'],
      );

      expect(snapshot.profile.nickName, 'Broken');
      expect(snapshot.operatorCount, 1);
      final AccountOperatorProgress operator =
          snapshot.operators['char_valid']!;
      expect(operator.level, 5);
      expect(operator.favorPoint, 0);
      expect(operator.skills, isEmpty);
      expect(operator.moduleStages, isEmpty);
      expect(operator.trustPercent, isNull);
      expect(snapshot.inventory.items['3001'], 0);
      expect(snapshot.inventory.items['30011'], 0);
    });

    test('locked skills are parsed but do not feed skillLevels', () {
      final String raw = jsonEncode(<String, Object?>{
        'user': <String, Object?>{
          'status': <String, Object?>{'nickName': 'LockedDoc'},
          'troop': <String, Object?>{
            'chars': <String, Object?>{
              '1': <String, Object?>{
                'charId': 'char_locked',
                'mainSkillLvl': 7,
                'skills': <Object?>[
                  <String, Object?>{
                    'skillId': 'locked',
                    'specializeLevel': 3,
                    'unlock': false,
                  },
                  <String, Object?>{
                    'skillId': 'unlocked',
                    'specializeLevel': 1,
                    'unlock': true,
                  },
                ],
              },
            },
          },
        },
      });

      final AccountSnapshot snapshot = parseAccountSnapshot(<String>[raw, '']);
      final AccountOperatorProgress progress =
          snapshot.operators['char_locked']!;

      expect(progress.skills, hasLength(2));
      expect(progress.skills.first.unlock, isFalse);
      expect(progress.skills.last.unlock, isTrue);
      expect(progress.skillLevels, <int>[8]);
    });

    test('returns an empty snapshot for invalid input', () {
      for (final List<String> inputs in <List<String>>[
        <String>[],
        <String>['not json'],
        <String>['[]'],
      ]) {
        final AccountSnapshot snapshot = parseAccountSnapshot(inputs);
        expect(snapshot.profile.nickName, isEmpty);
        expect(snapshot.operatorCount, 0);
        expect(snapshot.inventory.lmd, 0);
        expect(snapshot.fetchedAt, isNull);
      }
    });
  });

  group('parseAccountPlayerList', () {
    test('parses players and assist chars, discarding invalid entries', () {
      final List<AccountPlayer> players = parseAccountPlayerList(searchFixture);

      expect(players, hasLength(2));
      final AccountPlayer scout = players.first;
      expect(scout.nickName, 'Scout');
      expect(scout.nickNumber, '1111');
      expect(scout.uid, '1001');
      expect(scout.level, 60);
      expect(scout.resume, 'Hello');
      expect(scout.mainStageProgress, 'main_05-01');
      expect(scout.charCnt, 80);
      expect(scout.skinCnt, 4);
      expect(scout.secretary, 'char_103_angel');
      expect(scout.secretarySkinId, 'char_103_angel#2');
      expect(
        scout.registerTs,
        DateTime.fromMillisecondsSinceEpoch(
          1580000000 * Duration.millisecondsPerSecond,
          isUtc: true,
        ),
      );
      expect(
        scout.lastOnlineTime,
        DateTime.fromMillisecondsSinceEpoch(
          1700000000 * Duration.millisecondsPerSecond,
          isUtc: true,
        ),
      );
      expect(scout.assistCharList, hasLength(2));
      final AccountPlayerAssist angel = scout.assistCharList.first;
      expect(angel.charId, 'char_103_angel');
      expect(angel.elite, 2);
      expect(angel.potential, 1);
      expect(
        angel.skills.map((AccountOperatorSkill skill) => skill.effectiveLevel),
        <int>[7, 9],
      );
      expect(scout.assistCharList.last.skills.single.effectiveLevel, 10);

      final AccountPlayer rookie = players.last;
      expect(rookie.nickName, 'Rookie');
      expect(rookie.registerTs, isNull);
      expect(rookie.lastOnlineTime, isNull);
      expect(rookie.skinCnt, 0);
      expect(rookie.assistCharList, isEmpty);
    });

    test('accepts a wrapped result list', () {
      final List<AccountPlayer> players = parseAccountPlayerList(
        jsonEncode(<String, Object?>{'result': jsonDecode(searchFixture)}),
      );
      expect(players, hasLength(2));
    });

    test('returns an empty list for invalid input', () {
      expect(parseAccountPlayerList('not json'), isEmpty);
      expect(parseAccountPlayerList('{}'), isEmpty);
      expect(parseAccountPlayerList('[]'), isEmpty);
    });
  });

  group('AccountServer', () {
    test('the supported account servers stay EN, JP and KR in order', () {
      expect(
        kAccountSupportedServers.map((AccountServer server) => server.name),
        <String>['en', 'jp', 'kr'],
      );
    });

    test('maps only EN, JP and KR to the app servers', () {
      expect(AccountServer.en.toServer(), Server.en);
      expect(AccountServer.jp.toServer(), Server.jp);
      expect(AccountServer.kr.toServer(), Server.kr);
      expect(AccountServer.fromServer(Server.en), AccountServer.en);
      expect(AccountServer.fromServer(Server.jp), AccountServer.jp);
      expect(AccountServer.fromServer(Server.kr), AccountServer.kr);
      expect(AccountServer.fromServer(Server.cn), isNull);
      expect(AccountServer.fromServer(Server.tw), isNull);
      expect(AccountServer.fromName('JP'), AccountServer.jp);
      expect(AccountServer.fromName('tw'), isNull);
    });
  });

  group('AccountSession.fromJson', () {
    test('round-trips a valid session', () {
      final AccountSession session = AccountSession(
        server: AccountServer.jp,
        channelUid: 'channel-1',
        token: 'token-1',
        savedAt: DateTime.utc(2026, 12, 5, 12),
      );

      final AccountSession? restored =
          AccountSession.fromJson(session.toJson());

      expect(restored, isNotNull);
      expect(restored?.server, AccountServer.jp);
      expect(restored?.channelUid, 'channel-1');
      expect(restored?.token, 'token-1');
      expect(restored?.savedAt, DateTime.utc(2026, 12, 5, 12));
    });

    test('rejects unsupported servers, missing fields and wrong types', () {
      expect(
        AccountSession.fromJson(<String, Object?>{
          'server': 'tw',
          'channelUid': 'channel-1',
          'token': 'token-1',
        }),
        isNull,
      );
      expect(
        AccountSession.fromJson(<String, Object?>{
          'server': 'en',
          'channelUid': 'channel-1',
        }),
        isNull,
      );
      expect(
        AccountSession.fromJson(<String, Object?>{
          'server': 'en',
          'channelUid': 42,
          'token': 'token-1',
        }),
        isNull,
      );
      expect(
        AccountSession.fromJson(<String, Object?>{
          'server': 'en',
          'channelUid': 'channel-1',
          'token': '   ',
        }),
        isNull,
      );
      expect(AccountSession.fromJson(null), isNull);
    });
  });

  group('AccountStore', () {
    test('keeps the session in memory when Hive is not available', () async {
      final AccountStore store = AccountStore();
      await store.init();
      expect(store.isAvailable, isFalse);
      expect(store.readSession(), isNull);

      const AccountSession session = AccountSession(
        server: AccountServer.en,
        channelUid: 'channel-memory',
        token: 'token-memory',
      );
      await store.writeSession(session);
      expect(store.readSession()?.channelUid, 'channel-memory');

      await store.clearSession();
      expect(store.readSession(), isNull);
    });

    test('rejects an invalid session before writing', () async {
      final AccountStore store = AccountStore();
      await store.init();

      await expectLater(
        store.writeSession(
          const AccountSession(
            server: AccountServer.en,
            channelUid: '',
            token: 'token',
          ),
        ),
        throwsArgumentError,
      );
    });

    test('persists, validates and clears the session in Hive', () async {
      final Directory directory = await Directory.systemTemp.createTemp(
        'sagahelper_account_store_',
      );
      addTearDown(() async {
        await Hive.close();
        if (await directory.exists()) {
          await directory.delete(recursive: true);
        }
      });

      Hive.init(directory.path);
      final AccountStore store = AccountStore();
      await store.init();
      expect(store.isAvailable, isTrue);

      final AccountSession session = AccountSession(
        server: AccountServer.kr,
        channelUid: 'channel-hive',
        token: 'token-hive',
        savedAt: DateTime.utc(2026, 12, 5, 12),
      );
      await store.writeSession(session);

      final AccountSession? restored = store.readSession();
      expect(restored?.server, AccountServer.kr);
      expect(restored?.channelUid, 'channel-hive');
      expect(restored?.token, 'token-hive');

      final Box<dynamic> box = Hive.box<dynamic>(AccountStore.boxName);
      expect(box.get(AccountStore.sessionKey), isA<Map>());

      await box.put(AccountStore.sessionKey, <String, Object?>{
        'server': 'tw',
        'channelUid': 'channel-hive',
        'token': 'token-hive',
      });
      final AccountStore freshStore = AccountStore();
      await freshStore.init();
      expect(freshStore.readSession(), isNull);

      await store.writeSession(session);
      await store.clearSession();
      expect(box.get(AccountStore.sessionKey), isNull);
    });

    test('persists and expires the cached snapshot', () async {
      final Directory directory = await Directory.systemTemp.createTemp(
        'sagahelper_account_snapshot_',
      );
      addTearDown(() async {
        await Hive.close();
        if (await directory.exists()) {
          await directory.delete(recursive: true);
        }
      });

      Hive.init(directory.path);
      final AccountStore store = AccountStore();
      await store.init();
      expect(store.isAvailable, isTrue);

      final AccountSnapshot fresh = AccountSnapshot(
        profile: const AccountProfile(nickName: 'CachedDoc'),
        operators: const <String, AccountOperatorProgress>{},
        inventory: const AccountInventory(),
        fetchedAt: DateTime.now().toUtc(),
      );
      await store.writeSnapshot(fresh);
      expect(store.readSnapshot()?.profile.nickName, 'CachedDoc');

      final AccountSnapshot old = AccountSnapshot(
        profile: const AccountProfile(nickName: 'OldDoc'),
        operators: const <String, AccountOperatorProgress>{},
        inventory: const AccountInventory(),
        fetchedAt: DateTime.now().toUtc().subtract(const Duration(days: 8)),
      );
      await store.writeSnapshot(old);
      expect(store.readSnapshot(), isNull);
    });
  });
}
