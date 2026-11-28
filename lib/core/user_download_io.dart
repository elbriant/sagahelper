/// Stub nativo de [saveUrlToDownloads] (ver `user_download.dart`).
///
/// Nunca se ejecuta: los call sites guardan `kIsWeb` y en nativo descargan
/// con Flowder + notificaciones. Existe solo para que la fachada condicional
/// compile en IO.
Future<bool> saveUrlToDownloads(String url, String filename) async => false;
