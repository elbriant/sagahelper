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
  cn('cnVersion', 'cn', 'cn', 8),
  en('enVersion', 'en', 'en', -7),
  jp('jpVersion', 'jp', 'jp', 9),
  kr('krVersion', 'kr', 'kr', 9),
  tw('twVersion', 'tw', 'tw', 8);

  const Server(
    this.key,
    this.repoString,
    this.folderLabel,
    this.utcOffsetHours,
  );
  final String key;
  final String repoString;
  final String folderLabel;

  /// Diferencia fija con UTC usada por Home. No modela DST de EN.
  final int utcOffsetHours;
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
  moduleDetails('/excel/battle_equip_table.json'),

  /// enemy list: names, levels, abilities
  ///
  /// Extra: not part of the core set. It is downloaded on demand, so adding it
  /// to the core set would make every existing install look outdated.
  enemyHandbook('/excel/enemy_handbook_table.json'),

  /// item names and icons
  ///
  /// Extra: downloaded on demand by the items viewer and the materials helper.
  itemTable('/excel/item_table.json'),

  /// per-enemy stats (HP, ATK, DEF…) used by the entities viewer
  ///
  /// Extra: downloaded on demand when an enemy detail is opened.
  enemyStats('/levels/enemydata/enemy_database.json'),

  /// story catalog (groups, names, story paths) for the Stories viewer
  storyReview('/excel/story_review_table.json'),

  /// every script known to the game; the non-curated ones feed the extra catalog
  storyTable('/excel/story_table.json'),

  /// trust thresholds used to translate account favor points
  favorTable('/excel/favor_table.json');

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

  /// Files downloaded on demand by the features that need them.
  static List<String> get kExtraFiles => [
        enemyHandbook.path,
        itemTable.path,
      ];

  /// Archivos que SOLO se descargan on-demand: son demasiado grandes para
  /// meterlos en la descarga completa (la web re-descarga el gamedata en cada
  /// recarga y no debe arrastrar 11 MB de stats que quizá nadie abra, ni los
  /// índices de historias que solo necesita el lector).
  static List<String> get kOnDemandOnlyFiles => [
        enemyStats.path,
        storyReview.path,
        storyTable.path,
        favorTable.path,
      ];

  /// Files that make the gamedata usable by the main features. The extras are
  /// NOT here on purpose: `existFiles` decides whether an install is outdated,
  /// and adding the extras would force a full re-download on every user.
  static List<String> get kCoreFiles => values
      .where(
        (e) =>
            !kExtraFiles.contains(e.path) &&
            !kOnDemandOnlyFiles.contains(e.path),
      )
      .map((e) => e.path)
      .toList();

  /// Descarga completa: núcleo + extras (los on-demand-only se quedan fuera).
  static Set<String> get kFiles => values
      .where((e) => !kOnDemandOnlyFiles.contains(e.path))
      .map((e) => e.path)
      .toSet();
}

final serverProvider =
    NotifierProvider.family<ServerNotifier, ServerState, Server>(
  ServerNotifier.new,
);

final currentServerNotifierProvider = Provider<ServerNotifier>((ref) {
  final currentServer =
      ref.watch(configProvider.select((p) => p.currentServer));
  return ref.watch(serverProvider(currentServer).notifier);
});

final currentServerStateProvider = Provider<ServerState>((ref) {
  final currentServer =
      ref.watch(configProvider.select((p) => p.currentServer));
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

  /// Descargas de los archivos extra en vuelo, por archivo: evita que dos
  /// pantallas que piden el mismo archivo lo descarguen dos veces.
  final Map<String, Future<bool>> _extraDownloads = {};

  /// Descargas forzadas en vuelo (retry de índices truncados), por archivo.
  /// `_ensureExtraFile` comparte la operación para no abrir otro escritor.
  final Map<String, Future<bool>> _forceDownloads = {};
  int _forceDownloadGeneration = 0;

  /// Descarga completa en curso: los extras esperan a que termine y
  /// re-comprueban el archivo antes de abrir otro escritor sobre la ruta.
  Future<void>? _downloadInFlight;

  /// Borrado de la carpeta en curso: los extras esperan para no escribir en la
  /// carpeta que se está sustituyendo.
  Future<void>? _deleteInFlight;

  @override
  ServerState build() {
    final prefs = ref.read(sharedPreferencesProvider);
    serverLocalPath = LocalDataManager.localpathServer(server);
    serverLink = gamedataRepo(server);
    _source = GameDataSource(
      serverLink: serverLink,
      serverLocalPath: serverLocalPath,
    );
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

  /// [filePaths] null means the core set (see [GameFile.kCoreFiles]).
  Future<bool> existFiles([List<String>? filesPaths]) {
    return _source.existFiles(filesPaths ?? GameFile.kCoreFiles);
  }

  /// Descarga los archivos extra indicados (o todos) si no están. No cambia la
  /// versión del servidor ni borra los datos existentes: son datos que solo
  /// necesitan las features nuevas.
  ///
  /// Devuelve `true` si los extras pedidos quedan disponibles. Las llamadas
  /// simultáneas sobre el mismo archivo comparten la descarga.
  Future<bool> ensureExtraFiles({List<String>? files}) async {
    final List<String> wanted = files ?? GameFile.kExtraFiles;
    bool ready = true;
    for (final String file in wanted) {
      if (!await _ensureExtraFile(file)) ready = false;
    }
    return ready;
  }

  /// Fuerza la descarga de archivos extra aunque ya existan (índices de
  /// historias truncados por una descarga interrumpida).
  Future<bool> forceDownloadFiles({required List<String> files}) async {
    bool ready = true;
    for (final String file in files) {
      if (!await _forceDownloadFile(file)) ready = false;
    }
    return ready;
  }

  Future<bool> _forceDownloadFile(String file) {
    final Future<bool>? inFlight = _forceDownloads[file];
    if (inFlight != null) return inFlight;

    late final Future<bool> shared;
    shared = _runForceDownloadFile(file).whenComplete(() {
      if (identical(_forceDownloads[file], shared)) {
        _forceDownloads.remove(file);
      }
    });
    _forceDownloads[file] = shared;
    return shared;
  }

  Future<bool> _runForceDownloadFile(String file) async {
    final int generation = _forceDownloadGeneration;
    await _settleServerTransitions();
    if (generation != _forceDownloadGeneration) return false;

    final Future<bool>? extra = _extraDownloads[file];
    if (extra != null) {
      try {
        await extra;
      } catch (_) {
        // El resultado real lo decide la descarga forzada.
      }
    }
    await _settleServerTransitions();
    if (generation != _forceDownloadGeneration) return false;

    await _source.deleteFiles(<String>[file]);
    if (generation != _forceDownloadGeneration) return false;
    return _downloadExtraFile(file);
  }

  Future<bool> _ensureExtraFile(String file) async {
    final Future<bool>? forced = _forceDownloads[file];
    if (forced != null) return forced;

    if (await _settleUntilStable(file)) return true;

    // La sonda de conexión resuelve en unos ms: sin esperarla, el primer
    // estado parece "sin conexión" y la descarga se cancela sin motivo.
    try {
      await ref.read(connectivityProvider.future);
    } catch (_) {
      // Sin sonda se decide con el estado actual.
    }
    if (!ref.read(effectiveIsConnectedProvider)) return false;

    // La sonda puede haber tardado: un borrado o una descarga completa pudo
    // empezar mientras tanto.
    if (await _settleUntilStable(file)) return true;

    final Future<bool>? forcedNow = _forceDownloads[file];
    if (forcedNow != null) return forcedNow;

    final Future<bool>? inFlight = _extraDownloads[file];
    if (inFlight != null) return inFlight;

    final Future<bool> download = _downloadExtraFile(file);
    _extraDownloads[file] = download;
    try {
      return await download;
    } finally {
      if (identical(_extraDownloads[file], download)) {
        _extraDownloads.remove(file);
      }
    }
  }

  /// Espera a que no haya transición en curso y a que el archivo no aparezca
  /// entre la espera y el registro del extra. La comprobación final y el
  /// registro ocurren sin `await` intermedio.
  Future<bool> _settleUntilStable(String file) async {
    while (true) {
      await _settleServerTransitions();
      if (await _fileReady(file)) return true;
      if (_downloadInFlight == null && _deleteInFlight == null) return false;
    }
  }

  Future<bool> _fileReady(String file) async {
    try {
      return await existFiles([file]);
    } catch (_) {
      // Comprobar no es crítico: si falla, se intenta la descarga igualmente.
      return false;
    }
  }

  /// Espera a que terminen el borrado y la descarga completa en curso, si los
  /// hay. Se re-evalúa tras cada espera porque una transición puede encadenar
  /// con otra (borrar y luego descargar).
  Future<void> _settleServerTransitions() async {
    while (true) {
      final Future<void>? full = _downloadInFlight;
      final Future<void>? deleting = _deleteInFlight;
      if (full == null && deleting == null) return;
      final List<Future<void>> pending = <Future<void>>[
        if (full != null) full,
        if (deleting != null) deleting,
      ];
      try {
        await Future.wait(pending);
      } catch (_) {
        // Un fallo de la transición no debe impedir el reintento del extra.
      }
    }
  }

  Future<bool> _downloadExtraFile(String file) async {
    final taskId = ref.read(taskerProvider.notifier).addTask(
          'Preparing ${_fileLabel(file)} download...',
          watchdog: kTaskWatchdogDownload,
        );

    try {
      await _source.downloadFiles(
        [file],
        onFileDone: (String f) => ref
            .read(taskerProvider.notifier)
            .updateTask(taskId, 'Completed ${_fileLabel(f)} download...'),
        onFileError: (String f, Object error) {
          ref
              .read(taskerProvider.notifier)
              .updateTask(taskId, 'Error with ${_fileLabel(f)}');
          unawaited(
            ref
                .read(taskerProvider.notifier)
                .timedRemoveTask(taskId, seconds: 2),
          );
        },
      );

      final bool complete = await existFiles([file]);
      ref.read(taskerProvider.notifier).updateTask(
            taskId,
            complete
                ? 'Completed ${_fileLabel(file)} ≧◡≦'
                : 'Incomplete ${_fileLabel(file)}',
          );
      unawaited(
        ref.read(taskerProvider.notifier).timedRemoveTask(taskId, seconds: 2),
      );
      return complete;
    } catch (_) {
      ref
          .read(taskerProvider.notifier)
          .updateTask(taskId, 'Failed to download ${_fileLabel(file)}');
      unawaited(
        ref.read(taskerProvider.notifier).timedRemoveTask(taskId, seconds: 3),
      );
      return false;
    }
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
          result =
              responseSplitted[i].replaceFirst('VersionControl:', '').trim();
        }
      }

      return result;
    } else {
      throw Exception('Failed to load');
    }
  }

  Future<void> refresh() async {
    FreezeProbe.phase('rf:size');
    updateFolderSize();

    if (state.state == DataState.fetching ||
        state.state == DataState.downloading) {
      return;
    }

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
        ref
            .read(taskerProvider.notifier)
            .updateTask(taskId, 'Completed download ≧◡≦');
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

  String _fileLabel(String file) {
    return file.substring(
      max(0, file.lastIndexOf('/') + 1),
      file.lastIndexOf('.') > 0 ? file.lastIndexOf('.') : file.length - 1,
    );
  }

  Future<void> downloadLastest() async {
    final Future<void>? running = _downloadInFlight;
    if (running != null) return running;

    final Future<void> operation = _runDownloadLastest();
    _downloadInFlight = operation;
    try {
      await operation;
    } finally {
      if (identical(_downloadInFlight, operation)) _downloadInFlight = null;
    }
  }

  Future<void> _runDownloadLastest() async {
    // Idempotente: si ya hay una descarga en vuelo (p. ej. checkServer de Home
    // y un deep link de la ficha a la vez), no lanzar otra — la segunda vería
    // el servidor ya borrado.
    if (state.state == DataState.downloading) return;
    if (!ref.read(effectiveIsConnectedProvider)) {
      state = state.copyWith(state: DataState.error);
      SnackBarService.showSnackBar(
        'No internet connection',
        type: SnackBarType.failure,
      );
      return;
    }

    // La tarea SIEMPRE se retira (éxito, error o excepción) y el estado nunca
    // queda pegado en `downloading` (los guards de refresh y downloadLastest
    // lo bloquearían para siempre).
    final taskId = ref
        .read(taskerProvider.notifier)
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

      ref
          .read(taskerProvider.notifier)
          .updateTask(taskId, 'Starting download...');

      // Dentro del try: un fallo de red acaba en NetException y el catch lo
      // convierte en DataState.error.
      final String version = await fetchLastestVersion();
      FreezeProbe.phase('dl:version');

      await _source.downloadFiles(
        GameFile.kFiles.toList(),
        onFileStart: (file) {
          ref
              .read(taskerProvider.notifier)
              .updateTask(taskId, 'Starting ${_fileLabel(file)} download...');
        },
        onFileDone: (file) {
          ref
              .read(taskerProvider.notifier)
              .updateTask(taskId, 'Completed ${_fileLabel(file)} download...');
          FreezeProbe.phase('dl:done:${_fileLabel(file)}');
        },
        onFileError: (file, error) {
          ref
              .read(taskerProvider.notifier)
              .updateTask(taskId, 'Error with ${_fileLabel(file)}');
          ref.read(taskerProvider.notifier).timedRemoveTask(taskId, seconds: 2);
          state = state.copyWith(state: DataState.error);
          // Mensaje corto: el detalle técnico (dio/socket) no aporta al usuario.
          SnackBarService.showSnackBar(
            'Download failed. Retry again later.',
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
    final Future<void>? running = _deleteInFlight;
    if (running != null) return running;

    final Future<void> operation = _deleteServer();
    _deleteInFlight = operation;
    try {
      await operation;
    } finally {
      if (identical(_deleteInFlight, operation)) _deleteInFlight = null;
    }
  }

  Future<void> _deleteServer() async {
    _forceDownloadGeneration++;
    _extraDownloads.clear();
    _forceDownloads.clear();
    await _source.deleteServer();
    await updateFolderSize();
    await setVersion(null);

    state = state.copyWith(state: DataState.unknown);
  }
}
