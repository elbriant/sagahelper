import 'package:flowder/flowder.dart';
import 'package:sagahelper/models/config/types.dart' show OperatorDisplayMode;
import 'package:sagahelper/providers/server_provider.dart';

/// todo list
/// TODO: feature: show "new" badge on current version added operators
/// TODO: Operator cards can be wide (showing e2 art prob and some information in the sides) shoutout priconne tool
/// TODO: material upgrades
/// TODO: story reader lite
/// TODO: stage viewer
/// TODO: IS Item viewer
/// TODO: Enemy/entity viewer
/// TODO: account viewing with arkprts
/// TODO: penguin stats?
/// TODO: Material calculator (op upgrade??)
/// TODO: add brand logo to the skins viewer IN THE BACKGROUND
///
///
// TODO: maybe add real release date sorting with
// https://github.com/ArknightsAssets/releasever/blob/master/releasever.json

// TODO: maybe hold tap on elite, skill and mod to show cost material
// do a tip show to say this ||

/// bug list

/// TODO:  21+28 retratos 404 transparentes hasta tu fix upstream de sagapi-assets.
/*
1	char_1022_flwr2	Perfumer the Distilled	2026-01-09
2	char_1045_svash2	SilverAsh the Reignfrost	2025-11-01
3	char_1046_sbell2	Pramanix the Prerita	2025-11-01
4	char_1047_halo2	Astgenne the Lightchaser	2025-11-01
5	char_1050_chen3	Ch'en the Dawnstreak	2026-02-10
6	char_1051_headb2	Zima the Raging Tide	2026-04-07
7	char_2027_wang	Wang	2026-02-10
8	char_394_hadiya	Hadiya	2025-11-01
9	char_4031_liesel	Ripresa	2026-03-10
10	char_4037_demetr	Bellone	2026-03-10
11	char_4051_akkord	Akkord	2025-11-01
12	char_4056_titi	Titi	2026-01-09
13	char_4166_varkis	Varkáris	2026-01-09
14	char_4211_snhunt	Snow Hunter	2025-11-01
15	char_4212_nasti	Nasti	2025-12-05
16	char_4213_skybx	Skybox	2025-12-05
17	char_4214_cairn	Cairn	2025-12-05
18	char_4221_ju	Ju	2026-02-10
19	char_4222_taraxa	Taraxacum	2026-02-10
20	char_4223_botany	Botani	2026-04-07
21	char_4224_turdus	Ukusik	2026-04-07
 */
// ----------------- run time flags

Map<String, DownloaderCore> downloadsBackgroundCores = {};
bool flagFirstTimeCheck = false;
bool flagCheckForAppUpdates = false;

// ------------- constants

const String appVersion = "Beta 0.4.0";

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
String gamedataRepo(Server s) => switch (s) {
      Server.cn =>
        'https://raw.githubusercontent.com/Kengxxiao/ArknightsGameData/refs/heads/master/zh_CN/gamedata',
      _ =>
        'https://raw.githubusercontent.com/elbriant/sagapi-gamedata/refs/heads/gamedata/${s.repoString}/gamedata'
    };

// Assets from sagapi-assets repo
const String kAvatarRepo =
    'https://raw.githubusercontent.com/elbriant/sagapi-assets/refs/heads/assets/assets/charavatars';
const String kSkillRepo =
    'https://raw.githubusercontent.com/elbriant/sagapi-assets/refs/heads/assets/assets/skills';
const String kBaseSkillRepo =
    'https://raw.githubusercontent.com/elbriant/sagapi-assets/refs/heads/assets/assets/building_skill';
const String kTokenAvatarRepo =
    'https://raw.githubusercontent.com/elbriant/sagapi-assets/refs/heads/assets/assets/charavatars';
const String kPortraitRepo =
    'https://raw.githubusercontent.com/elbriant/sagapi-assets/refs/heads/assets/assets/charportraits';
const String kArtRepo =
    'https://raw.githubusercontent.com/elbriant/sagapi-assets/refs/heads/assets/assets/chararts';
const String kLogoRepo =
    'https://raw.githubusercontent.com/elbriant/sagapi-assets/refs/heads/assets/assets/logo';
const String kModImgRepo =
    'https://raw.githubusercontent.com/elbriant/sagapi-assets/refs/heads/assets/assets/ui/uniequipimg';
const String kModIconRepo =
    'https://raw.githubusercontent.com/elbriant/sagapi-assets/refs/heads/assets/assets/ui/uniequiptype';
const String kSubProfessionIconRepo =
    'https://raw.githubusercontent.com/elbriant/sagapi-assets/refs/heads/assets/assets/ui/subprofessionicon';
const String kSkinBrandLogoRepo =
    'https://raw.githubusercontent.com/elbriant/sagapi-assets/refs/heads/assets/assets/ui/brandimage';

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
const String kVoiceRepo = 'https://github.com/elbriant/sagapi-audio/raw/refs/heads/audio/audio';
