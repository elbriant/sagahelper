/// Base HTTP local para probar actualizaciones de gamedata.
///
/// Se activa con `--dart-define=GAMEDATA_BASE_URL=http://host:port`. Los builds
/// normales no definen nada y siguen usando el CDN de siempre.
const String kGamedataBaseUrl = String.fromEnvironment('GAMEDATA_BASE_URL');
