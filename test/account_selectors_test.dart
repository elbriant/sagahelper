import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/models/account/account_inventory.dart';
import 'package:sagahelper/models/account/account_operator.dart';
import 'package:sagahelper/models/account/account_profile.dart';
import 'package:sagahelper/models/account/account_snapshot.dart';
import 'package:sagahelper/models/materials/material_baseline.dart';
import 'package:sagahelper/providers/account/account_selectors.dart';

AccountSnapshot _snapshot(AccountOperatorProgress progress) {
  return AccountSnapshot(
    profile: const AccountProfile(nickName: 'Doc'),
    operators: <String, AccountOperatorProgress>{progress.charId: progress},
    inventory: const AccountInventory(),
    fetchedAt: DateTime.utc(2026, 12, 7),
  );
}

void main() {
  test('locked skills do not feed the account baseline', () {
    const AccountOperatorProgress progress = AccountOperatorProgress(
      charId: 'char_1',
      level: 60,
      evolvePhase: 2,
      potentialRank: 0,
      favorPoint: 0,
      mainSkillLvl: 7,
      skills: <AccountOperatorSkill>[
        AccountOperatorSkill(
          skillId: 'locked',
          specializeLevel: 3,
          unlock: false,
          effectiveLevel: 10,
        ),
        AccountOperatorSkill(
          skillId: 'unlocked',
          specializeLevel: 1,
          unlock: true,
          effectiveLevel: 8,
        ),
      ],
      modules: <String, AccountOperatorModule>{},
      moduleStages: <String, int>{},
      skin: '',
    );

    final MaterialBaseline? baseline =
        AccountBaselineSource(_snapshot(progress)).baselineFor('char_1');

    expect(baseline, isNotNull);
    expect(baseline!.skillLevels, <String, int>{'unlocked': 8});
  });
}
