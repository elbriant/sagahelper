// Registry de interés de imágenes: relaciona tokens de tile con índice y URLs
// y mantiene la pila de scopes de ruta.
//
// La cola sabe prioridad y scopes POR URL, pero no quién es el dueño de qué
// tile ni qué rango de índices está en pantalla; este registro aporta esas dos
// vistas. Al dar de baja un tile, su `releaseScope(token)` cancela sólo lo
// pendiente de ESE tile; lo compartido (iconos de subprofesión) sigue vivo
// hasta que lo deje el último.
//
// Es un singleton simple (no un provider Riverpod): es contabilidad entre
// widgets y la cola, nada se reactiviza a sus cambios (los grids se enteran
// por sus propios listeners) y así el `dispose()` de cualquier `State` puede
// usarlo sin `ref`.

import 'package:flutter/widgets.dart';

import 'package:sagahelper/core/image_fetch_queue.dart';

/// Registro de un tile: el índice que ocupa y sus URLs (imagen principal +
/// icono de subprofesión, compartido con otros tiles).
class _TileRecord {
  _TileRecord(this.index);

  final int index;
  final Set<String> urls = <String>{};
}

/// Registro (tile ↔ índice ↔ URL) + pila de scopes de ruta.
class ImageFetchRegistry {
  ImageFetchRegistry._();

  /// Instancia única (ver cabecera del fichero: singleton, no Riverpod).
  static final ImageFetchRegistry instance = ImageFetchRegistry._();

  final Map<Object, _TileRecord> _tiles = <Object, _TileRecord>{};
  final List<Object> _routeStack = <Object>[];
  final Set<VoidCallback> _scopeListeners = <VoidCallback>{};

  /// Token de la ruta que está arriba ahora (para priorizar sólo la visible).
  Object? get currentRoute => _routeStack.isEmpty ? null : _routeStack.last;

  // --- tiles -------------------------------------------------------------

  /// Registra (token ↔ índice ↔ URLs) al construir el tile. Sustituye las
  /// URLs del token: si el slot cambia de operador, las URLs viejas dejan de
  /// repriorizarse (la cancelación de todas ellas la hace el dispose del
  /// tile con `releaseScope`, que barre el token entero).
  void registerTile(
    Object token, {
    required int index,
    required Iterable<String> urls,
  }) {
    final _TileRecord record = _tiles.putIfAbsent(token, () => _TileRecord(index));
    record.urls
      ..clear()
      ..addAll(urls);
  }

  /// Baja de interés al dispose del tile. La cancelación real la hace el
  /// propio tile (`releaseScope`) un frame después; aquí sólo se deja de
  /// repriorizar sus URLs.
  void unregisterTile(Object token) {
    _tiles.remove(token);
  }

  /// Empuja a la cola la prioridad de todas las URLs registradas según el
  /// rango de índices visible (scroll/reshape). Por URL se toma el MÁXIMO
  /// entre sus tiles: una URL compartida entre un tile visible y uno
  /// oculto queda `visible` (la prioridad efectiva entre rutas distintas la
  /// resuelve la cola; aquí sólo se desempata entre tiles).
  void applyRange({required bool Function(int index) isVisible}) {
    final Map<String, ImageFetchPriority> byUrl = <String, ImageFetchPriority>{};
    for (final _TileRecord record in _tiles.values) {
      final ImageFetchPriority priority = isVisible(record.index)
          ? ImageFetchPriority.visible
          : ImageFetchPriority.prefetch;
      for (final String url in record.urls) {
        if (priority == ImageFetchPriority.visible) {
          byUrl[url] = ImageFetchPriority.visible;
        } else {
          byUrl.putIfAbsent(url, () => ImageFetchPriority.prefetch);
        }
      }
    }
    byUrl.forEach(ImageFetchQueue.instance.setPriority);
  }

  // --- pila de scopes de ruta ---------------------------------------------

  /// Montaje de un [ImageFetchScopeHost]: marca [token] como ruta actual
  /// (prioridad `visible`) y baja a `prefetch` lo pendiente de las rutas que
  /// quedan cubiertas; con la cola llena, lo de la ruta vieja queda por detrás
  /// de lo de la nueva. El despacho va en microtask, así que esta corrección
  /// síncrona llega a tiempo.
  void pushRoute(Object token) {
    _routeStack.add(token);
    ImageFetchScope.currentPriority = ImageFetchPriority.visible;
    // Todas las URLs registradas pertenecen a rutas de debajo: la recién
    // montada todavía no ha construido tiles.
    for (final _TileRecord record in _tiles.values) {
      for (final String url in record.urls) {
        ImageFetchQueue.instance.setPriority(url, ImageFetchPriority.prefetch);
      }
    }
  }

  /// Desmonte de un [ImageFetchScopeHost]: marca la ruta que queda encima,
  /// avisa a los que quedan vivos (el grid recupera su prioridad visible al
  /// volver) y vacía el alcance del token un FRAME DESPUÉS: cualquier
  /// `resolve()` del mismo frame (p. ej. la cabecera de la ficha con una URL
  /// compartida con el grid) registra su interés antes de la cancelación. Si
  /// el dispose ocurre en post-frame, el callback corre en el siguiente frame
  /// (siempre hay uno: un pop anima).
  void popRoute(Object token) {
    _routeStack.remove(token);
    ImageFetchScope.currentPriority = ImageFetchPriority.visible;
    for (final VoidCallback listener in List<VoidCallback>.of(_scopeListeners)) {
      listener();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ImageFetchQueue.instance.releaseScope(token);
    });
  }

  /// "Tu ruta volvió a ser la actual" (pop de la que la cubría): los
  /// suscriptores repriorizan con su rango visible.
  void addScopeListener(VoidCallback listener) {
    _scopeListeners.add(listener);
  }

  void removeScopeListener(VoidCallback listener) {
    _scopeListeners.remove(listener);
  }
}

/// Host de scope de ruta: envuelve el contenido de una ruta.
///
/// Al montar hace push del token (prioridad `visible`); al desmontar hace pop
/// (`releaseScope(token)` en el siguiente frame). Se monta el push ANTES de
/// que el contenido construya, así que la vista nueva registra sus URLs antes
/// de que la vieja se libere.
///
/// Se monta como mínimo en la ruta del grid y en la de la ficha. Los tabs
/// Archive/Art/Voice viven DENTRO de la ficha (keep-alive) ⇒ sus cambios no
/// desmontan este host y no disparan releases.
class ImageFetchScopeHost extends StatefulWidget {
  const ImageFetchScopeHost({super.key, required this.child});

  /// Contenido de la ruta.
  final Widget child;

  @override
  State<ImageFetchScopeHost> createState() => _ImageFetchScopeHostState();
}

class _ImageFetchScopeHostState extends State<ImageFetchScopeHost> {
  late final Object _token;

  @override
  void initState() {
    super.initState();
    _token = Object();
    ImageFetchRegistry.instance.pushRoute(_token);
  }

  @override
  void dispose() {
    ImageFetchRegistry.instance.popRoute(_token);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ImageFetchScopeToken(
        token: _token,
        child: widget.child,
      );
}

/// Expone el token de la ruta envuelta a los descendientes (árbol, no
/// estado global): así el grid sabe CUÁL es su scope de ruta aunque otra
/// ruta esté encima (el token se lee del árbol, no de un estado global).
class ImageFetchScopeToken extends InheritedWidget {
  const ImageFetchScopeToken({
    super.key,
    required this.token,
    required super.child,
  });

  /// Token del [ImageFetchScopeHost] más próximo por encima.
  final Object token;

  /// Token de la ruta envuelta, o `null` si no hay host por encima.
  static Object? of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<ImageFetchScopeToken>()
      ?.token;

  @override
  bool updateShouldNotify(ImageFetchScopeToken oldWidget) =>
      token != oldWidget.token;
}
