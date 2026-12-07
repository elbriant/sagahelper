import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/components/account/account_operator_banner.dart';
import 'package:sagahelper/models/account/account_operator.dart';
import 'package:sagahelper/models/operator.dart';

Operator _operator() {
  return Operator(
    operatorDict: <String, dynamic>{},
    id: 'char_416_zumama',
    name: 'Eunectes',
    rarity: 6,
    displayNumber: null,
    description: null,
    nationId: null,
    groupId: null,
    teamId: null,
    position: 'MELEE',
    profession: 'Defender',
    subProfessionId: 'artsprotector',
    tagList: const <dynamic>[],
    itemUsage: '',
    itemDesc: '',
    names: const <String>['Eunectes'],
    loreInfo: <String, dynamic>{},
    voiceLangDict: <String, dynamic>{},
    charWordsList: const <Map<String, dynamic>>[],
    skinsList: const <Map<String, dynamic>>[
      <String, dynamic>{
        'skinId': 'char_416_zumama@winter#5',
        'displaySkin': <String, dynamic>{'skinName': 'Dazzling Blue'},
      },
    ],
    trait: null,
    phases: const <dynamic>[],
    skills: const <dynamic>[],
    talents: const <dynamic>[],
    potentials: const <dynamic>[],
    favorKeyframes: const <dynamic>[],
    skillLvlMats: const <dynamic>[],
    baseSkills: <String, dynamic>{},
    modules: null,
    opPatched: false,
    altkey: null,
  );
}

AccountOperatorProgress _progress() {
  return AccountOperatorProgress(
    charId: 'char_416_zumama',
    level: 60,
    evolvePhase: 2,
    potentialRank: 0,
    favorPoint: 25570,
    mainSkillLvl: 7,
    skills: const <AccountOperatorSkill>[
      AccountOperatorSkill(
        skillId: 'skill_1',
        specializeLevel: 3,
        unlock: true,
        effectiveLevel: 10,
      ),
      AccountOperatorSkill(
        skillId: 'skill_2',
        specializeLevel: 2,
        unlock: true,
        effectiveLevel: 9,
      ),
      AccountOperatorSkill(
        skillId: 'skill_3',
        specializeLevel: 0,
        unlock: true,
        effectiveLevel: 7,
      ),
    ],
    modules: const <String, AccountOperatorModule>{
      'uniequip_1': AccountOperatorModule(
        equipId: 'uniequip_1',
        level: 3,
        locked: false,
        hide: false,
      ),
      'uniequip_2': AccountOperatorModule(
        equipId: 'uniequip_2',
        level: 1,
        locked: false,
        hide: false,
      ),
    },
    moduleStages: const <String, int>{
      'uniequip_1': 3,
      'uniequip_2': 1,
    },
    skin: 'char_416_zumama@winter#5',
    trustPercent: 200,
    obtainedAt: DateTime(2024, 11, 12),
  );
}

AccountOperatorProgress _progressWithLockedSkill() {
  final AccountOperatorProgress base = _progress();
  return AccountOperatorProgress(
    charId: base.charId,
    level: base.level,
    evolvePhase: base.elite,
    potentialRank: base.potential,
    favorPoint: base.favorPoint,
    mainSkillLvl: base.mainSkillLvl,
    skills: <AccountOperatorSkill>[
      ...base.skills,
      const AccountOperatorSkill(
        skillId: 'skill_locked',
        specializeLevel: 3,
        unlock: false,
        effectiveLevel: 10,
      ),
    ],
    modules: base.modules,
    moduleStages: base.moduleStages,
    skin: base.skin,
    trustPercent: base.trustPercent,
    obtainedAt: base.obtainedAt,
  );
}

void main() {
  testWidgets('renders every account fact without overflowing', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: true),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: AccountOperatorBanner(
              progress: _progress(),
              operator: _operator(),
              moduleLabels: const <String>['X3', 'Y1'],
            ),
          ),
        ),
      ),
    );

    expect(find.text('E2 · Lv 60'), findsOneWidget);
    expect(find.text('P1'), findsOneWidget);
    expect(find.text('200%'), findsOneWidget);
    expect(find.text('M3 · M2 · 7'), findsOneWidget);
    expect(find.text('X3 · Y1'), findsOneWidget);
    expect(find.text('25570'), findsOneWidget);
    expect(find.text('Dazzling Blue'), findsOneWidget);
    expect(find.text('12 Nov 2024'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('locked skills stay out of the account banner', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: true),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: AccountOperatorBanner(
              progress: _progressWithLockedSkill(),
              operator: _operator(),
            ),
          ),
        ),
      ),
    );

    expect(find.text('M3 · M2 · 7'), findsOneWidget);
    expect(find.text('M3 · M3 · M2 · 7'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps the unowned planning banner compact', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: true),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: AccountOperatorBanner(
              progress: null,
              operator: _operator(),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Not owned'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
