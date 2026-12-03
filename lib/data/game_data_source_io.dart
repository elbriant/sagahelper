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
    final cleanPath = relativePath.startsWith('/') ? relativePath.substring(1) : relativePath;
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
    for (var file in relativePaths) {
      bool fileExist = await File(_getSafePath(file)).exists();
      if (!fileExist) {
        return false;
      }
    }

    return true;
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
      DownloaderCore? activeCore;
      Timer? idleTimer;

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
          if (completer.isCompleted) {
            return;
          }
          completer.completeError(
            NetException(
              kind: NetErrorKind.timeout,
              message:
                  'Download stalled for ${kNetDownloadIdleTimeout.inSeconds} s',
              url: url,
            ),
          );
        });
      }

      final downloaderUtils = DownloaderUtils(
        file: File(_getSafePath(file)),
        onDone: () {
          stopIdleTimer();
          settleCompleter();
          if (completer.isCompleted) {
            return;
          }
          onFileDone?.call(file);
          completer.complete();
        },
        onError: (e) {
          stopIdleTimer();
          settleCompleter();
          if (completer.isCompleted) {
            return;
          }
          completer.completeError(e);
        },
        progressCallback: (current, total) {
          startIdleTimer();
        },
        progress: ProgressImplementation(),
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
        if (generation != _downloadGeneration) {
          stopIdleTimer();
          _pendingDownloads.remove(completer);
          unawaited(core.cancel().catchError((Object _) {}));
          if (!completer.isCompleted) {
            completer.completeError(
              NetException(
                kind: NetErrorKind.network,
                message: 'Download cancelled',
                url: url,
              ),
            );
          }
          break;
        }
        if (completer.isCompleted) continue;
        activeCore = core;
        _activeCores.add(core);
        downloadTasks.add(completer.future);
      } catch (e) {
        stopIdleTimer();
        _pendingDownloads.remove(completer);
        completer.future.ignore();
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

    if (firstError != null) {
      throw firstError;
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
    String serverSize = await DirStat.getDirStat(serverLocalPath).then((dirStat) {
      return dirStat.totalSizeString;
    });

    return (serverSize != '0 B') ? serverSize : null;
  }
}
