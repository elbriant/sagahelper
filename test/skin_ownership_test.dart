import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/core/account/skin_ownership.dart';
import 'package:sagahelper/models/account/account_operator.dart';

void main() {
  AccountOperatorProgress progress({
    int elite = 2,
    String skin = '',
    List<AccountOperatorSkill> skills = const <AccountOperatorSkill>[],
    Map<String, int> modules = const <String, int>{},
  }) {
    return AccountOperatorProgress(
      charId: 'char_103_angel',
      level: 60,
      evolvePhase: elite,
      potentialRank: 0,
      favorPoint: 0,
      mainSkillLvl: 7,
      skills: skills,
      modules: const <String, AccountOperatorModule>{},
      moduleStages: modules,
      skin: skin,
    );
  }

  group('defaultSkinElite', () {
    test('base es E0 y élite es E2', () {
      expect(defaultSkinElite('char_103_angel#1', 'char_103_angel'), 0);
      expect(defaultSkinElite('char_103_angel#2', 'char_103_angel'), 2);
    });

    test('las skins de pago no son por defecto', () {
      expect(defaultSkinElite('char_103_angel@sale#8', 'char_103_angel'), null);
      expect(defaultSkinElite('char_103_angel#3', 'char_103_angel'), null);
      expect(defaultSkinElite('char_002_amiya#2', 'char_103_angel'), null);
    });
  });

  group('accountOwnsSkin', () {
    test('E2 desbloquea el arte base y el de élite', () {
      final AccountOperatorProgress value = progress(elite: 2);
      expect(
        accountOwnsSkin(
          skinId: 'char_103_angel#1',
          operatorId: 'char_103_angel',
          progress: value,
          ownedSkins: const <String>{},
        ),
        isTrue,
      );
      expect(
        accountOwnsSkin(
          skinId: 'char_103_angel#2',
          operatorId: 'char_103_angel',
          progress: value,
          ownedSkins: const <String>{},
        ),
        isTrue,
      );
    });

    test('E1 no desbloquea todavía el arte de élite', () {
      final AccountOperatorProgress value = progress(elite: 1);
      expect(
        accountOwnsSkin(
          skinId: 'char_103_angel#2',
          operatorId: 'char_103_angel',
          progress: value,
          ownedSkins: const <String>{},
        ),
        isFalse,
      );
    });

    test('un arte base de otro id también cuenta por sufijo', () {
      final AccountOperatorProgress value = progress(elite: 2);
      expect(
        accountOwnsSkin(
          skinId: 'char_002_amiya#2',
          operatorId: 'char_103_angel',
          progress: value,
          ownedSkins: const <String>{},
        ),
        isTrue,
      );
    });

    test('las skins de pago dependen del inventario o del skin equipado', () {
      final AccountOperatorProgress value = progress(
        skin: 'char_103_angel@kfc#1',
      );
      expect(
        accountOwnsSkin(
          skinId: 'char_103_angel@sale#8',
          operatorId: 'char_103_angel',
          progress: value,
          ownedSkins: const <String>{'char_103_angel@sale#8'},
        ),
        isTrue,
      );
      expect(
        accountOwnsSkin(
          skinId: 'char_103_angel@kfc#1',
          operatorId: 'char_103_angel',
          progress: value,
          ownedSkins: const <String>{},
        ),
        isTrue,
      );
      expect(
        accountOwnsSkin(
          skinId: 'char_103_angel@wild#1',
          operatorId: 'char_103_angel',
          progress: value,
          ownedSkins: const <String>{},
        ),
        isFalse,
      );
    });
  });
}
