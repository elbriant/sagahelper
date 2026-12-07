import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/components/account/account_sidebar.dart';
import 'package:sagahelper/components/home/home_announcements.dart';
import 'package:sagahelper/components/home/home_main_widget.dart';
import 'package:sagahelper/components/home/home_orundum.dart';
import 'package:sagahelper/components/home/home_unlocked_today.dart';
import 'package:sagahelper/components/skeleton/constrained_content.dart';
import 'package:sagahelper/components/stored_image.dart';
import 'package:sagahelper/core/freeze_probe.dart';
import 'package:sagahelper/core/global_data.dart'
    show operatorAvatarUrl, operatorAvatarCacheFilename;
import 'package:sagahelper/core/notification_service.dart';
import 'package:sagahelper/core/server_time.dart';
import 'package:sagahelper/models/config/config_manager.dart';
import 'package:sagahelper/models/config/local_data_manager.dart';
import 'package:sagahelper/models/server_state.dart' show DataState;
import 'package:sagahelper/providers/account/account_provider.dart';
import 'package:sagahelper/providers/cache_provider.dart';
import 'package:sagahelper/providers/config_provider.dart';
import 'package:sagahelper/providers/connectivity_provider.dart';
import 'package:sagahelper/providers/server_provider.dart';
import 'package:flutter/material.dart';
import 'package:sagahelper/components/traslucent_ui.dart';
import 'package:sagahelper/core/global_data.dart'
    show flagFirstTimeCheck, flagCheckForAppUpdates;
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
  bool _drawerOpen = false;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    FreezeProbe.phase('home:init');

    _getServerTime();

    timer = Timer.periodic(
      const Duration(seconds: 1),
      (Timer t) => _getServerTime(),
    );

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
      configProvider.select((p) => p.currentServer),
      (Server? previous, Server next) {
        if (previous == next) return;
        _getServerTime();
      },
    );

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
    final Server server = ref.read(configProvider).currentServer;
    DateTime serverDateTime = serverWallClock(now, server);

    // day changes on 4:00am on all servers, not when 12:00am
    if (serverDateTime.hour >= 0 && serverDateTime.hour < 4) {
      serverDateTime = serverDateTime.subtract(const Duration(days: 1));
    }

    setState(() {
      serverCurrentDatetime = serverDateTime;
      resetTime = serverResetTime(now, server);
    });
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
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      ref.read(configProvider.notifier).updateSettings(
            ConfigKeys.homeNotificationRequestAccepted,
            res ?? false,
          );
    }
  }

  Future<bool> checkServer() async {
    final shouldCheckUpdate =
        ref.read(configProvider).checkGamedataUpdatesOnStart;
    final hasConnection = ref.read(effectiveIsConnectedProvider);
    if (flagFirstTimeCheck || !hasConnection) return false;
    // En web no hay gestor de descarga manual de gamedata: si faltan datos se
    // cargan solos aunque "check for updates on start" esté desactivado (ese
    // ajuste solo rige la comprobación de versiones, que en móvil sí tiene su
    // gestor manual).
    if (!kIsWeb && !shouldCheckUpdate) return false;
    flagFirstTimeCheck = true;
    FreezeProbe.phase('home:check');

    final taskId =
        ref.read(taskerProvider.notifier).addTask('Checking gamedata...');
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
      final hasAllFiles =
          await ref.read(currentServerNotifierProvider).existFiles();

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
        ref
            .read(taskerProvider.notifier)
            .updateTask(taskId, 'Checking gamedata updates...');
        FreezeProbe.phase('home:refresh');
        await ref.read(currentServerNotifierProvider).refresh();
        FreezeProbe.phase('home:after-refresh');
        bool lastAvailable =
            ref.read(currentServerStateProvider).state == DataState.hasUpdate;
        if (lastAvailable) {
          if (kIsWeb) {
            // web: sin notificaciones nativas → actualizar automáticamente
            finishTask('There is a game data update...');
            await ref.read(currentServerNotifierProvider).downloadLastest();
          } else {
            final currentVersion = ref.read(currentServerStateProvider).version;
            final lastestVersion = await ref
                .read(currentServerNotifierProvider)
                .fetchLastestVersion();

            finishTask('There is a game data update...');
            ref.read(notificationProvider).showNotification(
                  title: 'Game data update',
                  body:
                      'Current version: $currentVersion / Last version: $lastestVersion',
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
    final translucentUi =
        ref.watch(configProvider.select((p) => p.useTranslucentUi));
    final AccountState account = ref.watch(accountProvider);
    final bool hasAccount = account.session != null;
    final String? secretary = account.snapshot?.profile.secretary;
    final Widget accountIcon =
        hasAccount && secretary != null && secretary.isNotEmpty
            ? ClipOval(
                child: SizedBox(
                  width: 26,
                  height: 26,
                  child: StoredCustomImage(
                    filename: operatorAvatarCacheFilename(secretary),
                    type: CacheType.operatorAvatar,
                    imageUrl: operatorAvatarUrl(secretary),
                    fit: BoxFit.cover,
                  ),
                ),
              )
            : Icon(hasAccount ? Icons.person : Icons.person_outline);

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

    return PopScope(
      canPop: !_drawerOpen,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;
        final ScaffoldState? state = _scaffoldKey.currentState;
        if (state?.isDrawerOpen ?? false) state?.closeDrawer();
      },
      child: Scaffold(
        key: _scaffoldKey,
        extendBodyBehindAppBar: true,
        drawer: const AccountSidebar(),
        onDrawerChanged: (bool open) {
          if (_drawerOpen != open) setState(() => _drawerOpen = open);
        },
        appBar: AppBar(
          title: const Text('Home and News'),
          leading: IconButton(
            tooltip: 'Account',
            onPressed: () {
              ref.read(accountProvider.notifier).syncOnce();
              _scaffoldKey.currentState?.openDrawer();
            },
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                accountIcon,
                if (hasAccount)
                  const Positioned(
                    top: -1,
                    right: -1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.greenAccent,
                        shape: BoxShape.circle,
                      ),
                      child: SizedBox(width: 8, height: 8),
                    ),
                  ),
              ],
            ),
          ),
          flexibleSpace: translucentUi
              ? TranslucentWidget(
                  sigma: 3,
                  child: Container(color: Colors.transparent),
                )
              : null,
          backgroundColor: translucentUi
              ? Theme.of(context)
                  .colorScheme
                  .surfaceContainer
                  .withValues(alpha: 0.5)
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
      ),
    );
  }
}
