import 'package:http/http.dart' as http;

import 'package:sagahelper/core/net.dart';

/// Implementación web de `GameDataSource`: `http.get` con **caché en memoria**
/// (la caché HTTP del navegador es la segunda capa). La caché es estática para
/// sobrevivir a la recreación de notifiers y se vacía en `deleteServer`.
class GameDataSource {
  GameDataSource({
    required this.serverLink,
    required this.serverLocalPath,
  });

  final String serverLink;

  final String serverLocalPath;

  static final Map<String, Map<String, String>> _memoryCache = {};

  /// Peticiones en vuelo por `serverLink/ruta` para deduplicar descargas.
  static final Map<String, Future<String>> _inFlight = {};

  /// Generación por servidor; `deleteServer` la incrementa para invalidar las
  /// peticiones en vuelo.
  static final Map<String, int> _generations = {};

  Map<String, String> get _cache =>
      _memoryCache.putIfAbsent(serverLink, () => <String, String>{});

  int get _generation => _generations[serverLink] ?? 0;

  String _key(String filepath) => '$serverLink/$filepath';

  Uri _uri(String filepath) {
    final cleanPath =
        filepath.startsWith('/') ? filepath.substring(1) : filepath;
    return Uri.parse('$serverLink/$cleanPath');
  }

  Future<String> _fetchAndCache(
    String filepath,
    int generation, {
    required bool download,
  }) async {
    final uri = _uri(filepath);
    final response = await withRetry(
      () => http.get(uri),
      timeout: download ? kNetWebDownloadTimeout : kNetDataTimeout,
      retries: download ? kNetWebDownloadRetries : kNetDataRetries,
      backoff: download ? kNetWebDownloadBackoff : kNetDataBackoff,
      url: uri.toString(),
    );
    if (response.statusCode != 200) {
      throw Exception('Failed to load $filepath (HTTP ${response.statusCode})');
    }
    final body = response.body;
    if (generation == _generation) {
      _cache[filepath] = body;
    }
    return body;
  }

  Future<String> _fetch(String filepath, {bool download = false}) {
    final cached = _cache[filepath];
    if (cached != null && (cached.isNotEmpty || !download)) {
      return Future<String>.value(cached);
    }
    final key = _key(filepath);
    final inflight = _inFlight[key];
    if (inflight != null) {
      return inflight;
    }
    final generation = _generation;
    late final Future<String> chained;
    chained = _fetchAndCache(filepath, generation, download: download)
        .whenComplete(() {
      if (identical(_inFlight[key], chained)) {
        _inFlight.remove(key);
      }
    });
    _inFlight[key] = chained;
    return chained;
  }

  Future<void> deleteFiles(List<String> relativePaths) async {
    _generations[serverLink] = _generation + 1;
    for (final String file in relativePaths) {
      _cache.remove(file);
      _inFlight.remove(_key(file));
    }
  }

  Future<String> getFile(String filepath) {
    return _fetch(filepath);
  }

  Future<String?> tryGetFile(String filepath) async {
    try {
      return await _fetch(filepath);
    } catch (_) {
      return null;
    }
  }

  Future<bool> existFiles(List<String> relativePaths) async {
    final cache = _cache;
    for (final String file in relativePaths) {
      if (cache[file]?.isNotEmpty != true) return false;
    }

    return true;
  }

  /// Descarga en paralelo; [onFileError] no detiene el resto y, al terminar,
  /// se lanza el primer error si hubo alguno.
  Future<void> downloadFiles(
    List<String> relativePaths, {
    void Function(String relativePath)? onFileStart,
    void Function(String relativePath)? onFileDone,
    void Function(String relativePath, Object error)? onFileError,
  }) async {
    final queue = <String>[...relativePaths];
    Object? firstError;

    Future<void> worker() async {
      while (queue.isNotEmpty) {
        // Single-threaded: no hay await entre comprobar la cola y removeAt.
        final file = queue.removeAt(0);
        onFileStart?.call(file);
        try {
          await _fetch(file, download: true);
          onFileDone?.call(file);
        } catch (e) {
          firstError ??= e;
          onFileError?.call(file, e);
        }
      }
    }

    await Future.wait([
      worker(),
      worker(),
      worker(),
      worker(),
    ]);

    if (firstError != null) {
      throw firstError!;
    }
  }

  /// En web no hay disco: vacía la caché en memoria y descarta las peticiones
  /// en vuelo de este servidor para que no repueblen la caché con datos viejos.
  Future<void> deleteServer() async {
    _generations[serverLink] = _generation + 1;
    _memoryCache.remove(serverLink);
    final prefix = _key('');
    _inFlight.removeWhere((key, _) => key.startsWith(prefix));
  }

  /// En web no hay `DirStat`: siempre `null`.
  Future<String?> getFolderSize() async {
    return null;
  }
}
