import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/core/freeze_probe.dart';
import 'package:sagahelper/core/global_data.dart';
import 'package:sagahelper/core/net.dart';
import 'package:sagahelper/core/snack_bar_service.dart';
import 'package:sagahelper/data/game_data_source.dart';
import 'package:sagahelper/models/config/local_data_manager.dart';
import 'package:sagahelper/models/server_state.dart';
import 'package:sagahelper/providers/config_provider.dart';
import 'package:sagahelper/providers/connectivity_provider.dart';
import 'package:http/http.dart' as http;
import 'package:sagahelper/providers/tasker_provider.dart';

enum Server {
  cn('cnVersion', 'cn', 'cn'),
  en('enVersion', 'en', 'en'),
  jp('jpVersion', 'jp', 'jp'),
  kr('krVersion', 'kr', 'kr'),
  tw('twVersion', 'tw', 'tw');

  const Server(
    this.key,
    this.repoString,
    this.folderLabel,
  );
  final String key;
  final String repoString;
  final String folderLabel;
  String get serverString => folderLabel.toUpperCase();

  int toJson() => index;
  static Server? fromJson(int? index) {
    if (index == null || index < 0 || index >= Server.values.length) {
      return null;
    }
    return Server.values[index];
  }
}

enum GameFile {
  // Home data
  /// for now just used to know if weekly supply are forcefully open
  stages('/excel/stage_table.json'),

  // Metadata
  /// factions
  handbookTeam('/excel/handbook_team_table.json'),

  /// amiyi changes
  charPatch('/excel/char_patch_table.json'),

  /// related ops alters
  charMeta('/excel/char_meta_table.json'),

  /// for now only for game terminology dictionary
  gamedataConst('/excel/gamedata_const.json'),

  /// for now just to extract tag list from recruitment
  gacha('/excel/gacha_table.json'),

  // Operators
  /// operators table
  character('/excel/character_table.json'),

  /// lore
  handbookInfo('/excel/handbook_info_table.json'),

  /// voice
  charWord('/excel/charword_table.json'),

  /// skin
  skin('/excel/skin_table.json'),

  /// ranges
  ranges('/excel/range_table.json'),

  /// skills details
  skills('/excel/skill_table.json'),

  /// modules
  modules('/excel/uniequip_table.json'),

  /// base/building/riic skills
  buildingSkills('/excel/building_data.json'),

  /// module stats
  moduleDetails('/excel/battle_equip_table.json');

  final String path;
  const GameFile(this.path);

  static List<String> get kHomeFiles => [stages.path];

  static List<String> get kMetadataFiles => [
        handbookTeam.path,
        charPatch.path,
        charMeta.path,
        gamedataConst.path,
        gacha.path,
      ];

  static List<String> get kOpFiles => [
        character.path,
        handbookInfo.path,
        charWord.path,
        skin.path,
        ranges.path,
        skills.path,
        modules.path,
        buildingSkills.path,
        moduleDetails.path,
      ];

  static Set<String> get kFiles => values.map((e) => e.path).toSet();
}

final serverProvider = NotifierProvider.family<ServerNotifier, ServerState, Server>(
  ServerNotifier.new,
);

/// Provider que expone el notifier del servidor actual
final currentServerNotifierProvider = Provider<ServerNotifier>((ref) {
  final currentServer = ref.watch(configProvider.select((p) => p.currentServer));
  return ref.watch(serverProvider(currentServer).notifier);
});

/// Provider que expone el estado del servidor actual
final currentServerStateProvider = Provider<ServerState>((ref) {
  final currentServer = ref.watch(configProvider.select((p) => p.currentServer));
  return ref.watch(serverProvider(currentServer));
});

class ServerNotifier extends Notifier<ServerState> {
  ServerNotifier(this.server);
  final Server server;
  late final String serverLocalPath;
  late final String serverLink;

  /// Fachada de acceso a los archivos del servidor (disco/flowder en nativo,
  /// http + caché en memoria en web, ver lib/data/game_data_source.dart).
  late final GameDataSource _source;

  @override
  ServerState build() {
    final prefs = ref.read(sharedPreferencesProvider);
    serverLocalPath = LocalDataManager.localpathServer(server);
    serverLink = gamedataRepo(server);
    _source = GameDataSource(serverLink: serverLink, serverLocalPath: serverLocalPath);
    final version = prefs.getString(server.key);

    return ServerState(
      server: server,
      version: (version ?? '').isEmpty ? null : version,
    );
  }

  Future<String> getFile(String filepath) {
    return _source.getFile(filepath);
  }

  Future<String?> tryGetFile(String filepath) {
    return _source.tryGetFile(filepath);
  }

  Future<void> setVersion(String? version) async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(server.key, version ?? '');
    state = state.copyWith(version: version);
  }

  /// [filePaths] null means all files
  Future<bool> existFiles([List<String>? filesPaths]) {
    return _source.existFiles(filesPaths ?? GameFile.kFiles.toList());
  }

  Future<String> fetchLastestVersion() async {
    if (!ref.read(effectiveIsConnectedProvider)) {
      throw Exception('No internet connection');
    }
    // Sin timeout esta petición podía quedarse pendiente y bloquear `refresh()`
    // y la tarea del GlobalNotifier; al agotar lanza NetException → error.
    final dataVersionUrl = '$serverLink/excel/data_version.txt';
    FreezeProbe.phase('fv:get');
    final response = await withRetry(
      () => http.get(Uri.parse(dataVersionUrl)),
      timeout: kNetDataTimeout,
      retries: kNetDataRetries,
      backoff: kNetDataBackoff,
      url: dataVersionUrl,
    );
    FreezeProbe.phase('fv:parse');

    if (response.statusCode == 200) {
      const splitter = LineSplitter();
      final responseSplitted = splitter.convert(response.body);
      String result = '';

      for (var i = 0; i < responseSplitted.length; i++) {
        if (responseSplitted[i].startsWith('VersionControl:')) {
          result = responseSplitted[i].replaceFirst('VersionControl:', '').trim();
        }
      }

      return result;
    } else {
      throw Exception('Failed to load');
    }
  }

  /// Comprueba versión y archivos, actualiza el tamaño de carpeta y fija el
  /// `DataState` resultante.
  Future<void> refresh() async {
    FreezeProbe.phase('rf:size');
    updateFolderSize();

    if (state.state == DataState.fetching || state.state == DataState.downloading) return;

    FreezeProbe.phase('rf:fetching');
    state = state.copyWith(state: DataState.fetching);

    // `fetchLastestVersion` va con `withRetry`, así que este bloque acaba
    // siempre en éxito o en `DataState.error`; nunca queda `fetching`.
    try {
      FreezeProbe.phase('rf:version');
      final updateString = await fetchLastestVersion();
      FreezeProbe.phase('rf:files');
      final hasAllFiles = await existFiles();
      FreezeProbe.phase('rf:setstate');
      if (updateString != (state.version ?? '') || !hasAllFiles) {
        state = state.copyWith(
          state: DataState.hasUpdate,
        );
      } else {
        state = state.copyWith(
          state: DataState.upToDate,
        );
      }
    } catch (_) {
      state = state.copyWith(
        state: DataState.error,
      );
    } finally {
      // Red de seguridad: si un camino inesperado dejó `fetching`, fallarlo en
      // vez de bloquear los guards.
      if (state.state == DataState.fetching) {
        state = state.copyWith(
          state: DataState.error,
        );
      }
    }
  }

  /// En web la fachada devuelve `null` → queda oculto, no hay disco.
  Future<void> updateFolderSize() async {
    String? serverSize = await _source.getFolderSize();

    state = state.copyWith(
      folderSize: serverSize,
    );
  }

  void verifyDownloadedLastest(String version, {String? taskId}) async {
    // Esta función es `async void`: una excepción sin capturar saldría como
    // error no controlado y dejaría la tarea y `downloading` colgados.
    try {
      FreezeProbe.phase('vf:enter');
      final result = await existFiles();
      FreezeProbe.phase('vf:exist');

      if (!result) {
        // Descarga incompleta: estado error y tarea retirada; un `return` deja
        // 'Preparing download...' girando con `downloading` bloqueado.
        if (taskId != null) {
          ref.read(taskerProvider.notifier)
            ..updateTask(taskId, 'Download incomplete')
            ..timedRemoveTask(taskId, seconds: 3);
        }
        state = state.copyWith(
          state: DataState.error,
        );
        return;
      }

      await setVersion(version);
      FreezeProbe.phase('vf:version-set');
      await updateFolderSize();
      FreezeProbe.phase('vf:size-done');

      if (taskId != null) {
        ref.read(taskerProvider.notifier).updateTask(taskId, 'Completed download ≧◡≦');
        Future.delayed(const Duration(seconds: 2)).then((_) {
          ref.read(taskerProvider.notifier).removeTask(taskId);
        });
      }
      FreezeProbe.phase('vf:banner');
      state = state.copyWith(
        state: DataState.upToDate,
      );
      FreezeProbe.phase('vf:upToDate-set');
    } catch (_) {
      FreezeProbe.phase('vf:error');
      // Verificar falló: la tarea nunca puede quedar en la cola.
      if (taskId != null) {
        ref.read(taskerProvider.notifier)
          ..updateTask(taskId, 'Failed to verify download')
          ..timedRemoveTask(taskId, seconds: 3);
      }
      state = state.copyWith(
        state: DataState.error,
      );
    }
  }

  /// nombre legible de un archivo (sin carpeta ni extensión) para los
  /// mensajes de progreso de la tarea
  String _fileLabel(String file) {
    return file.substring(
      max(0, file.lastIndexOf('/') + 1),
      file.lastIndexOf('.') > 0 ? file.lastIndexOf('.') : file.length - 1,
    );
  }

  Future<void> downloadLastest() async {
    // Idempotente: si ya hay una descarga en vuelo (p. ej. checkServer de Home
    // y un deep link de la ficha a la vez), no lanzar otra — la segunda vería
    // el servidor ya borrado.
    if (state.state == DataState.downloading) return;
    if (!ref.read(effectiveIsConnectedProvider)) {
      state = state.copyWith(state: DataState.error);
      SnackBarService.showSnackBar('No internet connection', type: SnackBarType.failure);
      return;
    }

    // La tarea SIEMPRE se retira (éxito, error o excepción) y el estado nunca
    // queda pegado en `downloading` (los guards de refresh y downloadLastest
    // lo bloquearían para siempre).
    final taskId = ref.read(taskerProvider.notifier)
        .addTask('Preparing download...', watchdog: kTaskWatchdogDownload);
    // true cuando el flujo de éxito ya entregó la tarea a
    // verifyDownloadedLastest (que la retira ella sola).
    var taskTransferred = false;

    FreezeProbe.phase('dl:enter');
    try {
      await deleteServer();
      FreezeProbe.phase('dl:deleted');

      state = state.copyWith(
        state: DataState.downloading,
      );

      ref.read(taskerProvider.notifier).updateTask(taskId, 'Starting download...');

      // Dentro del try: un fallo de red acaba en NetException y el catch lo
      // convierte en DataState.error.
      final String version = await fetchLastestVersion();
      FreezeProbe.phase('dl:version');

      // la fachada hace el trabajo sucio (flowder en nativo, http en paralelo
      // en web) y nos cuenta el progreso vía callbacks
      await _source.downloadFiles(
        GameFile.kFiles.toList(),
        onFileStart: (file) {
          ref.read(taskerProvider.notifier)
              .updateTask(taskId, 'Starting ${_fileLabel(file)} download...');
        },
        onFileDone: (file) {
          ref.read(taskerProvider.notifier)
              .updateTask(taskId, 'Completed ${_fileLabel(file)} download...');
          FreezeProbe.phase('dl:done:${_fileLabel(file)}');
        },
        onFileError: (file, error) {
          ref.read(taskerProvider.notifier).updateTask(taskId, 'Error with ${_fileLabel(file)}');
          ref.read(taskerProvider.notifier).timedRemoveTask(taskId, seconds: 2);
          state = state.copyWith(state: DataState.error);
          SnackBarService.showSnackBar(
            'Server download error: $error',
            type: SnackBarType.failure,
          );
        },
      );

      verifyDownloadedLastest(version, taskId: taskId);
      FreezeProbe.phase('dl:verify-called');
      taskTransferred = true;
    } catch (_) {
      FreezeProbe.phase('dl:error');
      // Cualquier fallo (red, disco…) deja estado error + mensaje en la tarea;
      // el finally se encarga de retirarla.
      state = state.copyWith(state: DataState.error);
      ref.read(taskerProvider.notifier).updateTask(taskId, 'Download failed');
    } finally {
      if (!taskTransferred) {
        // Red de seguridad: retirar la tarea si nadie más lo hizo para que el
        // GlobalNotifier no quede girando.
        ref.read(taskerProvider.notifier).timedRemoveTask(taskId, seconds: 3);
      }
    }
  }

  Future<void> deleteServer() async {
    await _source.deleteServer();
    updateFolderSize();
    await setVersion(null);

    state = state.copyWith(state: DataState.unknown);
  }
}
