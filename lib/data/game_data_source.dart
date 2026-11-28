/// Fachada de acceso al gamedata de cada servidor.
///
/// Export condicional: en nativo se exporta la implementación IO (disco +
/// flowder) y en web la implementación HTTP con caché en memoria, de modo que
/// el código `dart:io` nunca se ejecuta en el navegador. Ambos archivos
/// declaran la misma API pública de `GameDataSource`; `ServerNotifier` no sabe
/// en qué plataforma está.
library;

export 'game_data_source_io.dart'
    if (dart.library.js_interop) 'game_data_source_web.dart';
