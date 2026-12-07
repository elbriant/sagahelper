import 'dart:async';
import 'dart:io';

import 'package:flowder/flowder.dart';
import 'package:path/path.dart' as p;
import 'package:sagahelper/core/net.dart';
import 'package:sagahelper/models/dir_stat.dart';

/// Implementación nativa de `GameDataSource`: `File`/`Directory` para el
/// disco, `flowder` para las descargas y `DirStat` para el tamaño.
class GameDataSource {
  GameDataSource({
    required this.serverLink,
    required this.serverLocalPath,
  });

  final String serverLink;

  final String serverLocalPath;

  int _downloadGeneration = 0;
  final Set<DownloaderCore> _activeCores = <DownloaderCore>{};
  final Set<Completer<void>> _pendingDownloads = <Completer<void>>{};

  String _getSafePath(String relativePath) {
    final cleanPath =
        relativePath.startsWith('/') ? relativePath.substring(1) : relativePath;
    return p.join(serverLocalPath, cleanPath);
  }

  Future<String> getFile(String filepath) async {
    return await File(_getSafePath(filepath)).readAsString();
  }

  Future<String?> tryGetFile(String filepath) async {
    if ((await File(_getSafePath(filepath)).exists())) {
      return await File(_getSafePath(filepath)).readAsString();
    } else {
      return null;
    }
  }

  Future<bool> existFiles(List<String> relativePaths) async {
    for (final String path in relativePaths) {
      final File file = File(_getSafePath(path));
      // Un archivo de 0 bytes es un resto de descarga fallida; tratarlo como
      // ausente evita que `ensureExtraFiles` lo dé por bueno para siempre.
      try {
        if (!await file.exists() || await file.length() == 0) return false;
      } catch (_) {
        return false;
      }
    }

    return true;
  }

  Future<void> deleteFiles(List<String> relativePaths) async {
    for (final String file in relativePaths) {
      try {
        await File(_getSafePath(file)).delete();
      } catch (_) {
        // Best-effort: el archivo puede no existir.
      }
    }
  }

  /// Descarga [relativePaths] con flowder. [onFileError] cubre fallos al
  /// lanzar cada archivo; los fallos en caliente se propagan al terminar.
  Future<void> downloadFiles(
    List<String> relativePaths, {
    void Function(String relativePath)? onFileStart,
    void Function(String relativePath)? onFileDone,
    void Function(String relativePath, Object error)? onFileError,
  }) async {
    final int generation = _downloadGeneration;
    final downloadTasks = <Future<void>>[];
    Object? firstError;

    for (final file in relativePaths) {
      if (generation != _downloadGeneration) break;

      final completer = Completer<void>();
      _pendingDownloads.add(completer);
      // Evita un error no controlado si el timer vence sin `Future.wait` suscrito.
      unawaited(completer.future.catchError((Object _) {}));
      final url = '$serverLink$file';
      final File target = File(_getSafePath(file));
      final ProgressImplementation progress = ProgressImplementation();
      DownloaderCore? activeCore;
      Timer? idleTimer;

      Future<void> discardPartial() async {
        try {
          await progress.resetProgress(url);
        } catch (_) {
          // La caché de progreso es best-effort.
        }
        try {
          if (await target.exists()) await target.delete();
        } catch (_) {
          // El archivo puede estar bloqueado; un 0-byte se ignora igualmente.
        }
      }

      void stopIdleTimer() {
        idleTimer?.cancel();
        idleTimer = null;
      }

      void settleCompleter() {
        _pendingDownloads.remove(completer);
        final core = activeCore;
        activeCore = null;
        if (core != null) _activeCores.remove(core);
      }

      void startIdleTimer() {
        stopIdleTimer();
        if (completer.isCompleted) {
          return;
        }
        idleTimer = Timer(kNetDownloadIdleTimeout, () {
          idleTimer = null;
          if (completer.isCompleted) {
            return;
          }
          final core = activeCore;
          settleCompleter();
          // Cancela el core para que un reintento no deje dos escritores sobre
          // el mismo archivo.
          if (core != null && !core.isCancelled) {
            unawaited(core.cancel().catchError((Object _) {}));
          }
          unawaited(discardPartial());
          if (completer.isCompleted) {
            return;
          }
          final NetException timeout = NetException(
            kind: NetErrorKind.timeout,
            message:
                'Download stalled for ${kNetDownloadIdleTimeout.inSeconds} s',
            url: url,
          );
          firstError ??= timeout;
          completer.completeError(timeout);
        });
      }

      final downloaderUtils = DownloaderUtils(
        file: target,
        onDone: () async {
          stopIdleTimer();
          settleCompleter();
          if (completer.isCompleted) return;
          bool written = false;
          try {
            written = await target.exists() && await target.length() > 0;
          } catch (_) {
            // Un archivo borrado por una cancelación simultánea no es válido.
          }
          if (!written) {
            await discardPartial();
            if (!completer.isCompleted) {
              completer.completeError(
                NetException(
                  kind: NetErrorKind.network,
                  message: 'Empty download',
                  url: url,
                ),
              );
            }
            return;
          }
          onFileDone?.call(file);
          completer.complete();
        },
        onError: (e) async {
          stopIdleTimer();
          settleCompleter();
          if (completer.isCompleted) return;
          await discardPartial();
          if (!completer.isCompleted) {
            completer.completeError(e);
          }
        },
        progressCallback: (current, total) {
          startIdleTimer();
        },
        progress: progress,
        deleteOnCancel: true,
      );

      onFileStart?.call(file);
      startIdleTimer();
      try {
        final core = await withRetry(
          () => Flowder.download(url, downloaderUtils),
          timeout: kNetDataTimeout,
          retries: 0,
          url: url,
        );
        if (generation != _downloadGeneration || completer.isCompleted) {
          stopIdleTimer();
          _pendingDownloads.remove(completer);
          // El timer pudo vencer mientras Flowder resolvía la cabecera: el core
          // recién devuelto no estaba en `activeCore`, así que hay que
          // cancelarlo aquí o seguiría escribiendo el target.
          if (!core.isCancelled) {
            try {
              await core.cancel();
            } catch (_) {
              // La cancelación es best-effort; el archivo se descarta igual.
            }
          }
          await discardPartial();
          final NetException error = NetException(
            kind: generation != _downloadGeneration
                ? NetErrorKind.network
                : NetErrorKind.timeout,
            message: generation != _downloadGeneration
                ? 'Download cancelled'
                : 'Download stalled for ${kNetDownloadIdleTimeout.inSeconds} s',
            url: url,
          );
          firstError ??= error;
          if (!completer.isCompleted) {
            completer.completeError(error);
          }
          if (generation != _downloadGeneration) break;
          continue;
        }
        activeCore = core;
        _activeCores.add(core);
        downloadTasks.add(completer.future);
      } catch (e) {
        stopIdleTimer();
        _pendingDownloads.remove(completer);
        completer.future.ignore();
        await discardPartial();
        if (!completer.isCompleted) {
          completer.completeError(e);
        }
        firstError ??= e;
        onFileError?.call(file, e);
      }
    }

    try {
      await Future.wait(downloadTasks);
    } catch (e) {
      firstError ??= e;
    }

    final Object? error = firstError;
    if (error != null) {
      throw error;
    }
  }

  /// Invalida las descargas en curso y cancela sus cores para que no sigan
  /// escribiendo en la carpeta que se va a borrar.
  Future<void> _cancelDownloads() async {
    _downloadGeneration++;
    final List<Completer<void>> pending = _pendingDownloads.toList();
    _pendingDownloads.clear();
    for (final Completer<void> completer in pending) {
      if (!completer.isCompleted) {
        completer.completeError(
          const NetException(
            kind: NetErrorKind.network,
            message: 'Download cancelled',
          ),
        );
      }
    }

    final List<DownloaderCore> cores = _activeCores.toList();
    _activeCores.clear();
    for (final DownloaderCore core in cores) {
      if (core.isCancelled) continue;
      try {
        await core.cancel();
      } catch (_) {
        // El archivo puede haberse borrado ya; la cancelación es best-effort.
      }
    }
  }

  Future<void> deleteServer() async {
    await _cancelDownloads();
    if (await Directory(serverLocalPath).exists()) {
      await Directory(serverLocalPath).delete(recursive: true);
    }
  }

  Future<String?> getFolderSize() async {
    String serverSize =
        await DirStat.getDirStat(serverLocalPath).then((dirStat) {
      return dirStat.totalSizeString;
    });

    return (serverSize != '0 B') ? serverSize : null;
  }
}
