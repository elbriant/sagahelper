/// Fachada de sincronización del fondo CSS de la app en web.
///
/// Export condicional al estilo de `core/user_download.dart`:
///
/// * **Web** (`web_background_web.dart`) → `setWebAppBackground` escribe la
///   variable CSS `--bg` (definida en `web/index.html`) en el `<body>`, de
///   modo que el fondo del propio `<body>` y del overlay de arranque sigue al
///   `scaffoldBackgroundColor` del tema activo.
/// * **IO** (`web_background_stub.dart`) → stub no-op: fuera de web no hay
///   DOM que pintar (Android/Windows).
///
/// Firma compartida por ambas variantes:
///
/// ```dart
/// void setWebAppBackground(String cssColor); // cssColor p. ej. '#RRGGBB'
/// ```
///
/// La conversión `Color` → hex la hace el llamante (que sí tiene Flutter);
/// ver `_cssHexColor` en `app.dart`.
library;

export 'web_background_stub.dart'
    if (dart.library.js_interop) 'web_background_web.dart';
