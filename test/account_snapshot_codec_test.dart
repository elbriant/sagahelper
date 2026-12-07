import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/core/account/account_parser.dart';
import 'package:sagahelper/core/account/account_snapshot_codec.dart';
import 'package:sagahelper/models/account/account_snapshot.dart';

const String _fixturesPath = 'test/fixtures/account';

String _readFixture(String name) {
  return File('$_fixturesPath/$name').readAsStringSync();
}

void main() {
  test('account snapshot round-trips through the cache codec', () {
    final AccountSnapshot snapshot = parseAccountSnapshot(<String>[
      _readFixture('account_raw_sample.json'),
      _readFixture('favor_table_sample.json'),
    ]);

    final AccountSnapshot? restored =
        accountSnapshotFromJson(accountSnapshotToJson(snapshot));

    expect(restored, isNotNull);
    expect(restored!.profile.nickName, snapshot.profile.nickName);
    expect(restored.profile.secretary, snapshot.profile.secretary);
    expect(restored.profile.level, snapshot.profile.level);
    expect(restored.fetchedAt, snapshot.fetchedAt);
    expect(restored.operatorCount, snapshot.operatorCount);
    expect(restored.ownedSkins, snapshot.ownedSkins);
    expect(restored.inventory.items, snapshot.inventory.items);
    final original = snapshot.operators['char_103_angel'];
    final copy = restored.operators['char_103_angel'];
    expect(copy, isNotNull);
    expect(copy!.level, original!.level);
    expect(copy.elite, original.elite);
    expect(copy.skills.length, original.skills.length);
    expect(copy.moduleStages, original.moduleStages);
    expect(copy.trustPercent, original.trustPercent);
    expect(copy.obtainedAt, original.obtainedAt);
  });

  test('corrupt cache payloads are rejected without throwing', () {
    expect(accountSnapshotFromJson(null), isNull);
    expect(accountSnapshotFromJson(<String, Object?>{}), isNull);
    expect(
      accountSnapshotFromJson(<String, Object?>{'profile': 'bad'}),
      isNull,
    );
  });
}
