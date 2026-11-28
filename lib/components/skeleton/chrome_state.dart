import 'package:flutter/foundation.dart';

/// `true` mientras hay una ruta **a pantalla completa** en primer plano (p. ej.
/// el visor de arte: `FullscreenArtsPage`). El chrome global (banners de tarea
/// y de offline) se oculta para no tapar el contenido ni robar altura a la
/// ruta, que además usa `SystemUiMode.immersiveSticky`.
///
/// Se usa un `ValueNotifier` (y no un provider) a propósito: las páginas lo
/// tocan desde `initState`/`dispose`, donde el `ref` de Riverpod ya no es
/// fiable; si `ref.read` lanzara dentro de `dispose`, se saltarían las líneas
/// siguientes —incluida la restauración de `SystemUiMode.edgeToEdge`— y la app
/// se quedaría en modo inmersivo.
final ValueNotifier<bool> fullscreenRouteNotifier = ValueNotifier<bool>(false);
