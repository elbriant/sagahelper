import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/providers/server_provider.dart';

void main() {
  group('GameFile groups', () {
    final Set<String> core = <String>{
      GameFile.stages.path,
      GameFile.handbookTeam.path,
      GameFile.charPatch.path,
      GameFile.charMeta.path,
      GameFile.gamedataConst.path,
      GameFile.gacha.path,
      GameFile.character.path,
      GameFile.handbookInfo.path,
      GameFile.charWord.path,
      GameFile.skin.path,
      GameFile.ranges.path,
      GameFile.skills.path,
      GameFile.modules.path,
      GameFile.buildingSkills.path,
      GameFile.moduleDetails.path,
    };
    final Set<String> extras = <String>{
      GameFile.enemyHandbook.path,
      GameFile.itemTable.path,
    };
    final Set<String> onDemand = <String>{
      GameFile.enemyStats.path,
      GameFile.storyReview.path,
      GameFile.storyTable.path,
      GameFile.favorTable.path,
    };

    test('the core set is exactly the shipped gamedata', () {
      expect(GameFile.kCoreFiles.toSet(), core);
    });

    test('the extra set is exactly the on-demand files in the full download',
        () {
      expect(GameFile.kExtraFiles.toSet(), extras);
    });

    test('the on-demand-only set is exact', () {
      expect(GameFile.kOnDemandOnlyFiles.toSet(), onDemand);
    });

    test('the full download set is exactly core plus extras', () {
      expect(GameFile.kFiles, <String>{...core, ...extras});
    });

    test('the groups partition every declared path', () {
      final Set<String> allPaths =
          GameFile.values.map((GameFile file) => file.path).toSet();
      expect(core.union(extras).union(onDemand), allPaths);
      expect(core.intersection(extras), isEmpty);
      expect(core.intersection(onDemand), isEmpty);
      expect(extras.intersection(onDemand), isEmpty);
    });

    test('no file path is declared twice', () {
      final List<String> paths =
          GameFile.values.map((GameFile file) => file.path).toList();
      expect(paths.toSet().length, paths.length);
    });
  });
}
