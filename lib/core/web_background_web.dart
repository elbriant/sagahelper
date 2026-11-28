import 'package:web/web.dart';

/// Escribe la variable CSS `--bg` con [cssColor] (p. ej. `#RRGGBB`) en el
/// `<body>` de la página.
///
/// `web/index.html` pinta el `<body>` con
/// `background-color: var(--bg) !important`; ese `!important` gana al style
/// inline `highlight` que deja `system_theme` cuando `computedStyleMap()`
/// revienta en Firefox. Al actualizar la variable desde Dart, el fondo (body,
/// overlay de arranque y huecos de las transiciones de ruta) sigue al
/// `scaffoldBackgroundColor` del tema activo: en tema oscuro la transparencia
/// de la transición no destapa el pastel de arranque.
///
/// Se escribe en `document.body` (tipado `HTMLElement?`, con `.style` directo)
/// y no en `documentElement` (que `package:web` tipa como `Element?`, sin
/// `.style`): las custom properties heredan, así que el `<body>` — donde
/// `var(--bg)` se consume junto a `#boot`, su descendiente — resuelve la
/// variable desde su propio estilo inline.
///
/// Con `package:web` puro ⇒ compila solo en web (la variante IO está en
/// `web_background_stub.dart`).
void setWebAppBackground(String cssColor) {
  document.body?.style.setProperty('--bg', cssColor);
}
