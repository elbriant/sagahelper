import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/components/home/home_announcements.dart';
import 'package:sagahelper/components/home/home_main_widget.dart';
import 'package:sagahelper/components/home/home_orundum.dart';
import 'package:sagahelper/components/home/home_unlocked_today.dart';
import 'package:sagahelper/components/skeleton/constrained_content.dart';
import 'package:sagahelper/core/freeze_probe.dart';
import 'package:sagahelper/core/notification_service.dart';
import 'package:sagahelper/models/config/config_manager.dart';
import 'package:sagahelper/models/server_state.dart' show DataState;
import 'package:sagahelper/providers/cache_provider.dart';
import 'package:sagahelper/providers/config_provider.dart';
import 'package:sagahelper/providers/connectivity_provider.dart';
import 'package:sagahelper/providers/server_provider.dart';
import 'package:flutter/material.dart';
import 'package:sagahelper/components/traslucent_ui.dart';
import 'package:sagahelper/core/global_data.dart' show flagFirstTimeCheck, flagCheckForAppUpdates;
import 'package:sagahelper/providers/tasker_provider.dart';
import 'package:sagahelper/utils/extensions.dart';
import 'package:sagahelper/utils/misc.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  late DateTime serverCurrentDatetime;
  late Timer timer;
  late DateTime resetTime;
  bool _buildLogged = false;

  @override
  void initState() {
    super.initState();
    FreezeProbe.phase('home:init');

    _getServerTime();
    resetTime = getResetTime();

    timer = Timer.periodic(const Duration(seconds: 1), (Timer t) => _getServerTime());

    WidgetsBinding.instance.addPostFrameCallback((_) {
      FreezeProbe.phase('home:postframe');
      requestNotification();
      if (kIsWeb) {
        // En web la carga de gamedata es automática y este widget puede
        // remontarse al volver a Home sin otro cambio de conectividad:
        // reintentar al montar. `flagFirstTimeCheck` evita duplicarlo.
        checkServer().then((didCheck) {
          // Cachear solo si la comprobación terminó: si retornó temprano, el
          // otro encadenamiento se encarga y se evita solapar el prefetch con
          // `deleteServer` de la descarga automática.
          if (didCheck) _cacheDependencies();
        });
      }
    });

    ref.listenManual(
      effectiveIsConnectedProvider,
      (prev, next) {
        if (next) {
          checkServer().then((didCheck) {
            // En móvil cachear aunque no se comprueben versiones; en web solo
            // tras una comprobación completa.
            if (!kIsWeb || didCheck) _cacheDependencies();
          });
          checkForUpdates();
        }
      },
      fireImmediately: false,
    );
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  void _getServerTime() {
    final DateTime now = DateTime.timestamp();
    DateTime serverDateTime;

    switch (ref.read(configProvider).currentServer) {
      case Server.cn:
        serverDateTime = now.add(const Duration(hours: 8)); // shanghai UTC+8
      case Server.en:
        serverDateTime = now.subtract(const Duration(hours: 7)); // UTC-7
      default:
        // jp / kr
        serverDateTime = now.add(const Duration(hours: 9)); // tokyo UTC+9
    }

    // day changes on 4:00am on all servers, not when 12:00am
    if (serverDateTime.hour >= 0 && serverDateTime.hour < 4) {
      serverDateTime = serverDateTime.subtract(const Duration(days: 1));
    }

    setState(() {
      serverCurrentDatetime = serverDateTime;
    });
  }

  /// basically utc +/- offset +/- server reset time (4:00am on all servers)
  DateTime getResetTime() {
    final DateTime now = DateTime.timestamp()
        .copyWith(hour: 0, minute: 0, second: 0, microsecond: 0, millisecond: 0);
    DateTime serverDateTime;

    // formula to get reset time in utc is
    // 4 (server reset) - [server offset]

    switch (ref.read(configProvider).currentServer) {
      case Server.cn:
        // 4 - 8 = -4
        serverDateTime = now.subtract(const Duration(hours: 4)); // shanghai UTC+8
      case Server.en:
        // 4 - (-7) = 11
        serverDateTime = now.add(const Duration(hours: 11)); // UTC-7
      default:
        // jp / kr
        // 4 - 9 = -5
        serverDateTime = now.subtract(const Duration(hours: 5)); // tokyo UTC+9
    }

    return serverDateTime;
  }

  void _cacheDependencies() async {
    if (ref.read(cacheProvider).cachedStageTable.isNotNull) {
      return;
    }
    FreezeProbe.phase('home:cacheDeps');
    ref.read(cacheProvider.notifier).cacheHomeDependecies();
  }

  void requestNotification() async {
    if (!ref.read(configProvider).homeNotificationRequestAccepted) {
      FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
          FlutterLocalNotificationsPlugin();
      final res = await flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      ref
          .read(configProvider.notifier)
          .updateSettings(ConfigKeys.homeNotificationRequestAccepted, res ?? false);
    }
  }

  Future<bool> checkServer() async {
    final shouldCheckUpdate = ref.read(configProvider).checkGamedataUpdatesOnStart;
    final hasConnection = ref.read(effectiveIsConnectedProvider);
    if (flagFirstTimeCheck || !hasConnection) return false;
    // En web no hay gestor de descarga manual de gamedata: si faltan datos se
    // cargan solos aunque "check for updates on start" esté desactivado (ese
    // ajuste solo rige la comprobación de versiones, que en móvil sí tiene su
    // gestor manual).
    if (!kIsWeb && !shouldCheckUpdate) return false;
    flagFirstTimeCheck = true;
    FreezeProbe.phase('home:check');

    final taskId = ref.read(taskerProvider.notifier).addTask('Checking gamedata...');
    // La tarea siempre termina (éxito o error); el flag evita retirarla dos
    // veces.
    var taskRemovalScheduled = false;
    void finishTask(String message) {
      FreezeProbe.phase('home:finish');
      taskRemovalScheduled = true;
      ref.read(taskerProvider.notifier)
        ..updateTask(taskId, message)
        ..timedRemoveTask(taskId);
    }

    try {
      FreezeProbe.phase('home:delay');
      await Future.delayed(const Duration(seconds: 1));
      FreezeProbe.phase('home:exist');
      final hasAllFiles = await ref.read(currentServerNotifierProvider).existFiles();

      final server = ref.read(currentServerStateProvider);

      if (server.version.isNull || !hasAllFiles) {
        finishTask('Downloading gamedata...');
        FreezeProbe.phase('home:dl');
        await ref.read(currentServerNotifierProvider).downloadLastest();
      } else if (!shouldCheckUpdate) {
        // Solo web llega aquí: datos completos y sin comprobación de versiones
        // → nada que hacer.
        finishTask('All good! ≧◡≦');
      } else {
        ref.read(taskerProvider.notifier).updateTask(taskId, 'Checking gamedata updates...');
        FreezeProbe.phase('home:refresh');
        await ref.read(currentServerNotifierProvider).refresh();
        FreezeProbe.phase('home:after-refresh');
        bool lastAvailable = ref.read(currentServerStateProvider).state == DataState.hasUpdate;
        if (lastAvailable) {
          if (kIsWeb) {
            // web: sin notificaciones nativas → actualizar automáticamente
            finishTask('There is a game data update...');
            await ref.read(currentServerNotifierProvider).downloadLastest();
          } else {
            final currentVersion = ref.read(currentServerStateProvider).version;
            final lastestVersion =
                await ref.read(currentServerNotifierProvider).fetchLastestVersion();

            finishTask('There is a game data update...');
            ref.read(notificationProvider).showNotification(
                  title: 'Game data update',
                  body: 'Current version: $currentVersion / Last version: $lastestVersion',
                  payload: NotificationPayloads.serverUpdate.payload,
                );
          }
        } else {
          finishTask('All good! ≧◡≦');
        }
      }
      return true;
    } catch (_) {
      // El fallo se reporta en la tarea (finally) y se permite un nuevo
      // intento en el próximo cambio de conectividad.
      flagFirstTimeCheck = false;
      return false;
    } finally {
      // Red de seguridad: si ninguna rama programó la retirada, marcar la
      // tarea en error y retirarla.
      if (!taskRemovalScheduled) {
        ref.read(taskerProvider.notifier)
          ..updateTask(taskId, 'Failed to check gamedata')
          ..timedRemoveTask(taskId, seconds: 3);
      }
    }
  }

  Future<void> checkForUpdates() async {
    final shouldCheckUpdate = ref.read(configProvider).checkAppUpdatesOnStart;
    final hasConnection = ref.read(effectiveIsConnectedProvider);
    if (flagCheckForAppUpdates || !shouldCheckUpdate || !hasConnection) return;
    flagCheckForAppUpdates = true;
    fetchUpdateAndAlert(hasConnection: hasConnection);
  }

  @override
  Widget build(BuildContext context) {
    if (!_buildLogged) {
      _buildLogged = true;
      FreezeProbe.phase('home:build1');
    }
    final translucentUi = ref.watch(configProvider.select((p) => p.useTranslucentUi));

    final children = [
      HomeMainWidget(
        serverTime: serverCurrentDatetime,
        serverResetTime: resetTime,
      ),
      const SizedBox(height: 40),
      HomeOrundum(
        serverTime: serverCurrentDatetime,
        serverResetTime: resetTime,
      ),
      const SizedBox(height: 40),
      HomeUnlockedToday(
        serverTime: serverCurrentDatetime,
      ),
      const SizedBox(height: 40),
      const HomeAnnouncements(),
    ];

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Home and News'),
        flexibleSpace: translucentUi
            ? TranslucentWidget(
                sigma: 3,
                child: Container(color: Colors.transparent),
              )
            : null,
        backgroundColor: translucentUi
            ? Theme.of(context).colorScheme.surfaceContainer.withValues(alpha: 0.5)
            : null,
        elevation: 0,
      ),
      // Contenido acotado y centrado en ventanas anchas.
      body: ConstrainedContent(
        maxWidth: 1100,
        // El Builder evalúa el padding DENTRO del body: solo ahí Scaffold
        // infla paddingOf.top con la altura de la appbar; en build es solo el
        // inset del sistema (0 en web).
        child: Builder(
          builder: (context) => ListView.builder(
            padding: EdgeInsets.fromLTRB(
              16.0,
              // paddingOf.top ya incluye la altura de la appbar
              // (extendBodyBehindAppBar): no sumar preferredSize.
              MediaQuery.paddingOf(context).top + 16.0,
              16.0,
              MediaQuery.paddingOf(context).bottom + 24.0,
            ),
            itemCount: children.length,
            itemBuilder: (context, index) => children[index],
          ),
        ),
      ),
    );
  }
}
