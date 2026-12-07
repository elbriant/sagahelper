import 'package:flowder/flowder.dart';
import 'package:sagahelper/core/gamedata_env.dart';
import 'package:sagahelper/models/config/types.dart' show OperatorDisplayMode;
import 'package:sagahelper/providers/server_provider.dart';

/// todo list
/// TODO: story
/// TODO: story reader lite
/// TODO: account viewing with arkprts

// TODO: maybe add real release date sorting with
// https://github.com/ArknightsAssets/releasever/blob/master/releasever.json
/// TODO: dynamic and chibi spine
/// TODO: IS Item viewer
/// TODO: add brand logo to the skins viewer IN THE BACKGROUND and originite cost for the skin in info

/// TODO: saga.ia for story or lore lookups???
/// TODO: stage viewer
/// TODO: comments with account??
/// TODO: penguin stats?

// TODO: languages: 2 kind of languages, app text = manually translated, game text = machine or api tranlation on demand? make it customizable how much it'll translate
// related to languages: first try using server languange and then translate, have an option to use officially translated language (for example EN language in EN server when using JP server), and then the translation, both have to be configurable

/// TODO: minigames???

/// bug list

// ----------------- run time flags

Map<String, DownloaderCore> downloadsBackgroundCores = {};
bool flagFirstTimeCheck = false;
bool flagCheckForAppUpdates = false;

// ------------- constants

const String appVersion = "Beta 0.7.0";

const Map<String, Map> credits = {
  "elbriant - Sagapi-gamedata": {
    "assets": "Providing the raw game data",
    "link": "https://github.com/elbriant/sagapi-gamedata",
  },
  "Kengxxiao - ArknightsGameData": {
    "assets": "Providing the raw game data for cn",
    "link": "https://github.com/Kengxxiao/ArknightsGameData",
  },
  "elbriant - Sagapi-assets": {
    "assets": "Various assets from CN data",
    "link": "https://github.com/elbriant/sagapi-assets/",
  },
  "elbriant - Sagapi-audio": {
    "assets": "Operators voicelines",
    "link": "https://github.com/elbriant/sagapi-audio/",
  },
  "Seseren - Twitter/X": {
    "assets": "Saga gifs",
    "link": "https://twitter.com/Seseren_kr",
  },
  "Arknights - hypergryph": {
    "assets":
        "Arknights is a trademark of Hypergryph and Yostar. \n This fan app is not officially affiliated with or endorsed by Hypergryph or Yostar. \n All rights to the Arknights intellectual property belong to their respective owners.",
    "link": "https://ak.hypergryph.com",
  },
};

// yes, i use github as a CDN
// maybe i'll consider to use Statically or something later

// gamedata from ArknightsGamedata repo
String gamedataRepo(Server s) {
  if (kGamedataBaseUrl.isNotEmpty) {
    final String base = kGamedataBaseUrl.endsWith('/')
        ? kGamedataBaseUrl.substring(0, kGamedataBaseUrl.length - 1)
        : kGamedataBaseUrl;
    return '$base/${s.repoString}/gamedata';
  }
  return switch (s) {
    Server.cn =>
      'https://raw.githubusercontent.com/Kengxxiao/ArknightsGameData/refs/heads/master/zh_CN/gamedata',
    _ =>
      'https://raw.githubusercontent.com/elbriant/sagapi-gamedata/refs/heads/gamedata/${s.repoString}/gamedata'
  };
}

// Assets from sagapi-assets repo
const String kSagapiAssetsBase =
    'https://raw.githubusercontent.com/elbriant/sagapi-assets/refs/heads/assets/assets';
const String kAvatarRepo = '$kSagapiAssetsBase/charavatars';
const String kSkillRepo = '$kSagapiAssetsBase/skills';
const String kBaseSkillRepo = '$kSagapiAssetsBase/building_skill';
const String kTokenAvatarRepo = kAvatarRepo;
const String kPortraitRepo = '$kSagapiAssetsBase/charportraits';
const String kArtRepo = '$kSagapiAssetsBase/chararts';
const String kLogoRepo = '$kSagapiAssetsBase/logo';
const String kModImgRepo = '$kSagapiAssetsBase/ui/uniequipimg';
const String kModIconRepo = '$kSagapiAssetsBase/ui/uniequiptype';

// El CDN usa mayúsculas en estos nombres de tipoIcon.
const Map<String, String> kModuleIconNameExceptions = {
  'trp-d': 'TRP-D',
  'rpr-y': 'RPR-Y',
  'pri-x': 'PRI-X',
};

String moduleIconUrl(String typeIcon) =>
    '$kModIconRepo/${kModuleIconNameExceptions[typeIcon.toLowerCase()] ?? typeIcon.toLowerCase()}.png';
const String kSubProfessionIconRepo =
    '$kSagapiAssetsBase/ui/subprofessionicon';
const String kSkinBrandLogoRepo = '$kSagapiAssetsBase/ui/brandimage';

const String kStoryCharacterRepo = '$kSagapiAssetsBase/avg/characters';
const String kStoryBackgroundRepo = '$kSagapiAssetsBase/avg/backgrounds';
const String kStoryImageRepo = '$kSagapiAssetsBase/avg/images';
const String kStoryItemRepo = '$kSagapiAssetsBase/avg/items';

const String kEnemyImgRepo = '$kSagapiAssetsBase/enemies';
const String kItemIconRepo = '$kSagapiAssetsBase/items';

String itemIconUrl(String iconId) => '$kItemIconRepo/$iconId.png';

// Operadores cuyo avatar/portrait canónico es la variante _2 (viven aquí para
// que proveedores y componentes puedan construir la URL sin importarse entre sí)
const List<String> opIdMustHaveE2avatar = [
  'char_1037_amiya3',
];

String operatorAvatarUrl(String operatorId) =>
    '$kAvatarRepo/$operatorId${opIdMustHaveE2avatar.contains(operatorId) ? '_2' : ''}.png';

String operatorAvatarCacheFilename(String operatorId) =>
    '$operatorId${opIdMustHaveE2avatar.contains(operatorId) ? '_2' : ''}_dl${OperatorDisplayMode.avatar.index}.png';

const List<String> opIdMustHaveE2Portrait = [
  'char_1001_amiya2',
  'char_1037_amiya3',
];

// Voice Assets from sagapi-audio repo
const String kVoiceRepo =
    'https://github.com/elbriant/sagapi-audio/raw/refs/heads/audio/audio';
