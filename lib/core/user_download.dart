/// Fachada de descarga de archivos de usuario.
///
/// Export condicional al estilo de `data/game_data_source.dart`:
///
/// * **Web** (`user_download_web.dart`) → `saveUrlToDownloads` hace
///   `fetch` → `Blob` → `URL.createObjectURL` → `<a download>` → click →
///   `revokeObjectURL`. Guarda en las Descargas del navegador sin tocar
///   canales de plataforma (`package:web` + `dart:js_interop`).
/// * **IO** (`user_download_io.dart`) → stub no-op que devuelve `false`:
///   en nativo los call sites usan Flowder + notificaciones y solo llegan
///   a la rama web bajo un guard `kIsWeb`.
library;

export 'user_download_io.dart'
    if (dart.library.js_interop) 'user_download_web.dart';
