import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'package:sagahelper/core/net.dart';

/// Prioridad con la que una imagen entra a la cola global de descarga.
///
/// La prioridad **efectiva** de una URL es la máxima entre sus interesados
/// vivos (los iconos de subprofesión se repiten entre tiles).
enum ImageFetchPriority {
  /// En pantalla ahora mismo (o sin registry): se despacha primero.
  visible,

  /// Construida fuera de viewport (cacheExtent) o repriorizada: se despacha
  /// cuando no haya nada [visible] esperando.
  prefetch,
}

/// Entrada cancelada estando aún en cola (la vista que la pidió murió).
///
/// El `Future` falla ⇒ Flutter purga esa entrada del `ImageCache` ⇒ un
/// remount (o un `resolve()` nuevo) vuelve a pedirla. **Nunca** debe quedar
/// un `Completer` sin completar: colgaría el `ImageStreamCompleter` para
/// siempre (imagen fantasma que jamás se recarga).
class ImageFetchCancelled implements Exception {
  ImageFetchCancelled(this.url);

  /// URL que no llegó a despacharse (o se abandonó tras un fallo en vuelo).
  final String url;

  @override
  String toString() => 'ImageFetchCancelled($url)';
}

/// Prioridad de la vista que está construyendo widgets AHORA.
///
/// Captura **síncrona**: `cachedImageProvider()` lee [currentPriority] al
/// crearse, dentro del `build` del tile. El scope no es global: cada widget
/// pasa el token de su host (`ImageFetchScopeToken.of(context)`); sin host,
/// `null` ⇒ la entrada no se cancela.
class ImageFetchScope {
  /// Prioridad por defecto de lo que se pida durante el build actual.
  static ImageFetchPriority currentPriority = ImageFetchPriority.visible;
}

/// Estado interno de una entrada de la cola.
enum _EntryState {
  /// En cola, a la espera de hueco.
  queued,

  /// Esperando el backoff tras un fallo (NO ocupa hueco).
  waiting,

  /// Descarga en curso (ocupa hueco; no se cancela, sólo se "olvida" el scope).
  dispatched,

  /// Terminada (éxito, fallo o cancelación).
  done,
}

class _Entry {
  _Entry({required this.url, required this.priority});

  final String url;
  ImageFetchPriority priority;
  final Completer<Uint8List> completer = Completer<Uint8List>();

  /// Scopes (vistas) vivos que quieren esta URL.
  final Set<Object> scopes = <Object>{};

  /// `true` si alguna vez tuvo scope: con scopes vacíos se cancela (salvo
  /// [everUnscoped]).
  bool everScoped = false;

  /// `true` si algún consumidor pidió la URL sin scope: no se cancela nunca.
  bool everUnscoped = false;

  _EntryState state = _EntryState.queued;

  /// Fallos acumulados (reintentos usados: `kNetImageRetries` = 2).
  int failedAttempts = 0;

  /// Orden de inserción (FIFO dentro de la misma prioridad).
  int seq = 0;
}

/// Cola global de descarga de imágenes con límite de concurrencia,
/// dedup por URL, prioridad por viewport y abandono por scope de vista.
class ImageFetchQueue {
  ImageFetchQueue._();

  /// Instancia única de la cola.
  static final ImageFetchQueue instance = ImageFetchQueue._();

  /// Límite de descargas simultáneas.
  static const int maxConcurrent = 4;

  final List<_Entry> _entries = <_Entry>[]; // en cola (siempre ordenadas)
  final Set<_Entry> _waiting = <_Entry>{}; // en backoff (fuera del hueco)
  final Set<_Entry> _dispatched = <_Entry>{}; // en vuelo (el límite)
  final Map<String, _Entry> _byUrl = <String, _Entry>{};

  final math.Random _random = math.Random();
  int _nextSeq = 0;
  int _maxInFlight = 0;
  int _cancelledCount = 0;
  bool _pumpScheduled = false;

  /// Un cliente por sesión: `http.get` creaba uno por imagen y multiplicaba los
  /// handshakes contra el CDN. La cola vive toda la app, así que no se cierra.
  final http.Client _client = http.Client();

  /// Retenciones activas de despacho: mientras >0 el pump no gasta slots.
  /// Cada `holdDispatch()` se empareja con un `releaseDispatch()` en el
  /// post-frame del scroll que lo pidió.
  int _holds = 0;

  /// Sólo con `--dart-define=imgqDebug=true`: `false` constante en el build
  /// normal, así dart2js poda los diagnósticos por completo.
  static const bool _imgqDebug = bool.fromEnvironment('imgqDebug');

  void _dbg(String msg) {
    // ignore: avoid_print // debug PODADO en build normal (const false).
    if (_imgqDebug) print('[imgq] $msg');
  }

  static String _short(String url) {
    final int i = url.lastIndexOf('/');
    return i >= 0 ? url.substring(i + 1) : url;
  }

  /// Peticiones descargando ahora mismo.
  int get inFlight => _dispatched.length;

  /// Peticiones pendientes (en cola + esperando backoff).
  int get queued => _entries.length + _waiting.length;

  /// Máximo de peticiones simultáneas observado (diagnóstico/QA).
  int get maxInFlight => _maxInFlight;

  /// Cancelaciones acumuladas (entradas abandonadas en cola/backoff).
  int get cancelled => _cancelledCount;

  /// ¿Existe una entrada viva para [url] (cola, backoff o vuelo)?
  ///
  /// Lo usa `NetImage.resolveStreamForKey` para detectar un pendiente del
  /// `ImageCache` cuya entrada de cola murió cancelada.
  bool hasEntry(String url) => _byUrl.containsKey(url);

  /// Descarga compartida por URL (dedup en cola, en vuelo y en backoff).
  ///
  /// [priority] es la prioridad inicial (máximo entre interesados) y [scope]
  /// la vista que la pidió; al morir esa vista, `releaseScope` cancela la
  /// entrada sólo si ningún otro scope vivo la necesita. Sin scope (`null`)
  /// la entrada no se cancela nunca.
  Future<Uint8List> fetch(
    String url, {
    ImageFetchPriority priority = ImageFetchPriority.visible,
    Object? scope,
  }) {
    final existing = _byUrl[url];
    if (existing != null) {
      _addInterest(existing, scope, priority);
      _schedulePump();
      return existing.completer.future;
    }
    final entry = _Entry(url: url, priority: priority);
    _addInterest(entry, scope, priority);
    entry.seq = _nextSeq++;
    _byUrl[url] = entry;
    _entries.add(entry);
    _sort();
    _dbg('fetch+ ${_short(url)} ${priority.name} e=${_entries.length}');
    _schedulePump();
    return entry.completer.future;
  }

  /// Reprioriza una entrada aún pendiente (scroll del grid). Las ya
  /// despachadas no se tocan: están en vuelo y no se abortan.
  void setPriority(String url, ImageFetchPriority priority) {
    final entry = _byUrl[url];
    if (entry == null || entry.state == _EntryState.dispatched) return;
    entry.priority = priority;
    _sort();
    _schedulePump();
  }

  /// Registra la vista viva que **resuelve** esta URL (llamado desde
  /// `NetImage.resolve()`, síncrono), para que `releaseScope` no cancele una
  /// URL compartida entre vistas; además promueve la prioridad si la nueva
  /// vista la pide [priority].
  void registerScope(
    String url,
    Object? scope, [
    ImageFetchPriority priority = ImageFetchPriority.visible,
  ]) {
    final entry = _byUrl[url];
    if (entry == null) return;
    _addInterest(entry, scope, priority);
    _schedulePump();
  }

  /// Fin de vista: cancela (sólo si siguen pendientes) las entradas cuyo
  /// conjunto de scopes queda vacío y que nunca se pidieron sin scope. Las
  /// despachadas terminan solas; si fallan en vuelo sin scopes vivos, se
  /// abandona el reintento.
  void releaseScope(Object scope) {
    var changed = false;
    for (final entry in _entries.toList(growable: false)) {
      if (entry.scopes.remove(scope) &&
          entry.scopes.isEmpty &&
          !entry.everUnscoped) {
        _cancel(entry);
        changed = true;
      }
    }
    for (final entry in _waiting.toList(growable: false)) {
      if (entry.scopes.remove(scope) &&
          entry.scopes.isEmpty &&
          !entry.everUnscoped) {
        _cancel(entry);
        changed = true;
      }
    }
    for (final entry in _dispatched) {
      // En vuelo NO se aborta: sólo se olvida el scope. Si al fallar no
      // queda ningún scope vivo, se abandona ahí (sin reintentar).
      entry.scopes.remove(scope);
    }
    if (changed) _schedulePump();
  }

  /// Bloquea el despacho hasta el `releaseDispatch()` correspondiente.
  ///
  /// Lo usa la ruta del grid en `_onScroll`: entre el evento de scroll y el
  /// frame que construye los tiles nuevos del destino, la cola **no conoce**
  /// aún las entradas visibles; sin retención, una liberación de slot en esa
  /// ventana gastaría slots en prefetch y las filas visibles no serían las
  /// primeras de la timeline. El par hold/release vive en el mismo método y
  /// el post-frame siempre corre (el propio scroll programa el frame), así
  /// que no puede quedar retención huérfana.
  void holdDispatch() {
    _holds++;
    _dbg('hold → $_holds');
  }

  /// Libera una retención; al llegar a 0 vuelve a bombar la cola.
  void releaseDispatch() {
    if (_holds > 0) _holds--;
    _dbg('release → $_holds');
    if (_holds == 0) _schedulePump();
  }

  // --- internals ---------------------------------------------------------

  void _addInterest(_Entry entry, Object? scope, ImageFetchPriority priority) {
    if (scope != null) {
      entry.scopes.add(scope);
      entry.everScoped = true;
    } else {
      entry.everUnscoped = true;
    }
    if (entry.state != _EntryState.dispatched &&
        _rank(priority) > _rank(entry.priority)) {
      entry.priority = priority;
      _sort();
    }
  }

  static int _rank(ImageFetchPriority priority) =>
      priority == ImageFetchPriority.visible ? 1 : 0;

  void _sort() {
    if (_entries.length < 2) return;
    _entries.sort((a, b) {
      final byPriority = _rank(b.priority).compareTo(_rank(a.priority));
      return byPriority != 0 ? byPriority : a.seq.compareTo(b.seq);
    });
  }

  /// Encola el despacho como microtask para que TODA la pasada de build
  /// registre sus prioridades antes de que salga la primera petición (los
  /// tiles de cacheExtent no colapsan los huecos).
  void _schedulePump() {
    if (_pumpScheduled) return;
    _pumpScheduled = true;
    scheduleMicrotask(_pump);
  }

  void _pump() {
    _pumpScheduled = false;
    // Retención activa (scroll → frame): no despachar hasta el post-frame
    // que la libera; `releaseDispatch` vuelve a agendar el pump.
    if (_holds > 0) {
      _dbg('pump BLOCKED holds=$_holds e=${_entries.length} '
          'w=${_waiting.length} d=${_dispatched.length}');
      return;
    }
    int n = 0;
    while (_dispatched.length < maxConcurrent && _entries.isNotEmpty) {
      final entry = _entries.removeAt(0);
      if (entry.state != _EntryState.queued) continue;
      _dispatch(entry);
      n++;
    }
    if (_dispatched.length > _maxInFlight) {
      _maxInFlight = _dispatched.length;
    }
    if (n > 0) {
      _dbg('pump n=$n e=${_entries.length} w=${_waiting.length} '
          'd=${_dispatched.length} holds=$_holds');
    }
  }

  void _dispatch(_Entry entry) {
    entry.state = _EntryState.dispatched;
    _dispatched.add(entry);
    _dbg('dispatch ${_short(entry.url)} ${entry.priority.name} '
        'e=${_entries.length} d=${_dispatched.length}');
    unawaited(_runAttempt(entry));
  }

  Future<void> _runAttempt(_Entry entry) async {
    try {
      final bytes = await _download(entry.url);
      _dispatched.remove(entry);
      if (identical(_byUrl[entry.url], entry)) _byUrl.remove(entry.url);
      entry.state = _EntryState.done;
      if (!entry.completer.isCompleted) entry.completer.complete(bytes);
    } catch (error, stackTrace) {
      _dispatched.remove(entry);
      if (entry.completer.isCompleted) {
        // Cancelado mientras volaba: nada que hacer.
      } else if (entry.everScoped &&
          entry.scopes.isEmpty &&
          !entry.everUnscoped) {
        // La vista que la pidió murió mientras estaba en vuelo: se abandona
        // (sin abortar lo que ya se descargaba; sólo sin reintentar).
        _cancel(entry);
      } else if (error is NetException &&
          isRetryableNetError(error) &&
          entry.failedAttempts < kNetImageRetries) {
        entry.failedAttempts++;
        _scheduleRetry(entry);
      } else {
        if (identical(_byUrl[entry.url], entry)) _byUrl.remove(entry.url);
        entry.state = _EntryState.done;
        entry.completer.completeError(error, stackTrace);
      }
    } finally {
      _schedulePump();
    }
  }

  /// Backoff con jitter ±30 % FUERA del hueco: la entrada queda en
  /// [_waiting] (no ocupa slot) y el resto de la cola sigue avanzando.
  void _scheduleRetry(_Entry entry) {
    entry.state = _EntryState.waiting;
    _waiting.add(entry);
    _dbg('retry#${entry.failedAttempts} ${_short(entry.url)} '
        'w=${_waiting.length}');
    final index = entry.failedAttempts - 1;
    final seconds = index < kNetImageBackoff.length
        ? kNetImageBackoff[index]
        : kNetImageBackoff.last;
    final jitteredMs =
        (seconds * 1000 * (0.7 + _random.nextDouble() * 0.6)).round();
    final backoff = Duration(milliseconds: jitteredMs);
    Timer(backoff, () => _afterBackoff(entry));
  }

  /// Reencola la entrada tras el backoff (fuera del hueco) o la cancela si
  /// murió su vista mientras esperaba y nunca se pidió sin scope.
  void _afterBackoff(_Entry entry) {
    _waiting.remove(entry);
    if (entry.completer.isCompleted) return; // cancelado durante la espera
    if (entry.everScoped && entry.scopes.isEmpty && !entry.everUnscoped) {
      _cancel(entry);
      _schedulePump();
      return;
    }
    entry.state = _EntryState.queued;
    _entries.add(entry);
    _sort();
    _schedulePump();
  }

  void _cancel(_Entry entry) {
    entry.state = _EntryState.done;
    _entries.remove(entry);
    _waiting.remove(entry);
    _dispatched.remove(entry);
    if (identical(_byUrl[entry.url], entry)) _byUrl.remove(entry.url);
    _cancelledCount++;
    _dbg('cancel ${_short(entry.url)} scopes=${entry.scopes.length} '
        'e=${_entries.length} d=${_dispatched.length}');
    if (!entry.completer.isCompleted) {
      // Falla el Future ⇒ Flutter purga el ImageCache y un remount vuelve
      // a pedirla. Nunca se deja un Completer huérfano pendiente.
      entry.completer.completeError(ImageFetchCancelled(entry.url));
    }
  }

  /// Un solo intento: el timeout por intento y su clasificación (≥400 ⇒
  /// `NetException` http, red ⇒ network, resto sin clasificar) viven en
  /// `netAttempt` de net.dart, el mismo ladrillo que usa `withRetry`, así que
  /// este fichero no duplica criterio. La política de reintento (4xx no,
  /// 5xx/timeout/red sí, hasta `kNetImageRetries`) la aplica `_runAttempt` con
  /// `isRetryableNetError`.
  Future<Uint8List> _download(String url) async {
    final response = await netAttempt(
      () => _client.get(Uri.parse(url)),
      timeout: kNetImageTimeout,
      url: url,
    );
    return response.bodyBytes;
  }
}
