import 'dart:js_interop';

import 'package:web/web.dart';

/// `https://github.com/{o}/{r}/raw/{ref}/{p}` →
/// `https://raw.githubusercontent.com/{o}/{r}/{ref}/{p}`.
///
/// El 302 de `github.com` manda `Access-Control-Allow-Origin:` **vacío** y el
/// navegador rechaza el `fetch` ("header contains the invalid value ''");
/// el destino `raw.githubusercontent.com` sí manda `*` (por eso las imágenes
/// cargan). En nativo no hace falta (sin CORS).
String _normalizeGithubRaw(String url) {
  const prefix = 'https://github.com/';
  if (!url.startsWith(prefix)) return url;
  final String rest = url.substring(prefix.length);
  final int idx = rest.indexOf('/raw/');
  if (idx < 0) return url;
  return 'https://raw.githubusercontent.com/'
      '${rest.substring(0, idx)}/${rest.substring(idx + 5)}';
}

/// Guarda el recurso [url] en las Descargas del navegador como [filename]:
/// `fetch` → `Blob` → object URL → `<a download>` → click → `revokeObjectURL`.
///
/// Devuelve `false` si la red falla o la respuesta no es 2xx (p.ej. el
/// recurso no manda CORS): el caller muestra un SnackBar de error.
Future<bool> saveUrlToDownloads(String url, String filename) async {
  try {
    final Response resp = await window.fetch(_normalizeGithubRaw(url).toJS).toDart;
    if (!resp.ok) return false;
    final Blob blob = await resp.blob().toDart;
    final String objectUrl = URL.createObjectURL(blob);
    final HTMLAnchorElement anchor =
        document.createElement('a') as HTMLAnchorElement;
    anchor
      ..href = objectUrl
      ..download = filename
      ..style.display = 'none';
    document.body?.appendChild(anchor);
    anchor.click();
    anchor.remove();
    // Revocar con retraso: si se revoca antes de que el navegador procese el
    // click, la descarga no arranca.
    Future<void>.delayed(const Duration(seconds: 1), () {
      URL.revokeObjectURL(objectUrl);
    });
    return true;
  } catch (_) {
    return false;
  }
}
