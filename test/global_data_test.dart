import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/core/global_data.dart';

const String _base =
    'https://raw.githubusercontent.com/elbriant/sagapi-assets/refs/heads/assets/assets';

void main() {
  test('sagapi asset repositories are composed from the shared base', () {
    expect(kSagapiAssetsBase, _base);
    expect(kAvatarRepo, '$_base/charavatars');
    expect(kTokenAvatarRepo, kAvatarRepo);
    expect(kSkillRepo, '$_base/skills');
    expect(kBaseSkillRepo, '$_base/building_skill');
    expect(kSubProfessionIconRepo, '$_base/ui/subprofessionicon');
    expect(kSkinBrandLogoRepo, '$_base/ui/brandimage');
    expect(kEnemyImgRepo, '$_base/enemies');
    expect(kItemIconRepo, '$_base/items');
    expect(kStoryCharacterRepo, '$_base/avg/characters');
    expect(kStoryBackgroundRepo, '$_base/avg/backgrounds');
    expect(kStoryImageRepo, '$_base/avg/images');
    expect(kStoryItemRepo, '$_base/avg/items');
  });
}
