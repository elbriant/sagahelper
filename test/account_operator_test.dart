import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/components/operator_info_page/operator_skill.dart';
import 'package:sagahelper/models/account/account_operator.dart';

AccountOperatorProgress _progress() {
  return const AccountOperatorProgress(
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
}

void main() {
  test('module levels are 1-based in raw data and 0-based in the UI', () {
    expect(accountModuleStageIndex(0, 2), 0);
    expect(accountModuleStageIndex(1, 2), 0);
    expect(accountModuleStageIndex(2, 2), 1);
    expect(accountModuleStageIndex(3, 2), 2);
  });

  test('module stage index clamps to the stages available', () {
    expect(accountModuleStageIndex(3, 1), 1);
    expect(accountModuleStageIndex(1, 0), 0);
  });

  test('locked skills do not contribute skill levels', () {
    expect(_progress().skillLevels, <int>[8]);
  });

  test('locked skills do not raise the minimum slider index', () {
    final AccountOperatorProgress progress = _progress();
    expect(
      accountSkillLevelIndex(progress, <String, dynamic>{'skillId': 'locked'}),
      0,
    );
    expect(
      accountSkillLevelIndex(
        progress,
        <String, dynamic>{'skillId': 'unlocked'},
      ),
      7,
    );
  });
}
