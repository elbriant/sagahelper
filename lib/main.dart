import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce/hive.dart';
import 'package:sagahelper/app.dart';
import 'package:sagahelper/core/asset_service.dart';
import 'package:sagahelper/core/freeze_probe.dart';
import 'package:sagahelper/core/notification_service.dart';
import 'package:sagahelper/models/account/account_store.dart';
import 'package:sagahelper/models/config/config_manager.dart';
import 'package:sagahelper/models/config/local_data_manager.dart'
    show LocalDataManager;
import 'package:sagahelper/models/context_data.dart';
import 'package:sagahelper/models/favorites/favorites_manager.dart';
import 'package:sagahelper/models/materials/material_plan_store.dart';
import 'package:sagahelper/models/news/operator_news_store.dart';
import 'package:sagahelper/models/stories/story_progress_store.dart';
import 'package:sagahelper/providers/account/account_provider.dart';
import 'package:sagahelper/providers/config_provider.dart';
import 'package:sagahelper/providers/context_provider.dart';
import 'package:sagahelper/providers/favorites_provider.dart';
import 'package:sagahelper/providers/material_plan_provider.dart';
import 'package:sagahelper/providers/operator_news_provider.dart';
import 'package:sagahelper/providers/stories/story_progress_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:system_theme/system_theme.dart';
import 'package:flutter_logs/flutter_logs.dart';
import 'package:go_router/go_router.dart';

/// true si el accent del sistema cargó bien (nunca en web: `computedStyleMap`
/// no existe).
///
/// En web `SystemTheme.accentColor.accent` queda en el `fallbackColor` (grey,
/// acromático); con la variante `vibrant` Material Color Utilities recuperaría
/// el tono por defecto M3. Con este flag a `false`, `dynamicTheme` usa
/// `DynamicSchemeVariant.monochrome` (croma 0) ⇒ paleta blanco y negro.
/// Debe fijarse antes de `runApp`: `dynamicTheme` es lazy y congela su primera
/// lectura.
bool systemAccentAvailable = false;

void main() async {
  // URL strategy PATH (sin "#"): en web `/operators/:id` en vez de
  // `/#/operators/:id`; fuera de web el paquete exporta un stub. Debe ir antes
  // de `runApp`: la estrategia se congela en la primera lectura de
  // `defaultRouteName` y el engine solo permite establecerla una vez.
  usePathUrlStrategy();

  WidgetsFlutterBinding.ensureInitialized();

  FreezeProbe.start();
  FreezeProbe.phase('main:init');

  FreezeProbe.phase('main:accent');
  SystemTheme.fallbackColor = Colors.grey;
  if (kIsWeb) {
    // El inicializador estático de `SystemTheme.accentColor` dispara un
    // `load()` no esperado que siempre falla en web ("Unknown color format",
    // PlatformException), y ese future no se puede capturar con try/catch.
    // Forzar el inicializador dentro de una zone guardada registra el fallo
    // esperado en vez de dejarlo como error async no capturado.
    runZonedGuarded(
      () => SystemTheme.accentColor,
      (error, stack) => debugPrint(
        'system_theme accent load failed (expected on web): $error',
      ),
    );
  } else {
    try {
      await SystemTheme.accentColor.load();
      systemAccentAvailable = true;
    } catch (e) {
      // Si falla, se conserva SystemTheme.fallbackColor.
      debugPrint(
        'SystemTheme.accentColor.load() failed, using fallback color: $e',
      );
    }
  }

  FreezeProbe.phase('main:orient');
  if (!kIsWeb) {
    // Portrait lock solo en teléfonos; las tablets siguen el layout responsive
    // y deben poder rotar. Web nunca se bloqueó.
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    final shortestSide = view.physicalSize.shortestSide / view.devicePixelRatio;
    if (shortestSide < 600) {
      await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
        DeviceOrientation.portraitUp,
      ]);
    }
  }

  FreezeProbe.phase('main:logs');
  if (!kIsWeb && Platform.isAndroid) {
    await FlutterLogs.initLogs(
      logLevelsEnabled: [
        LogLevel.INFO,
        LogLevel.WARNING,
        LogLevel.ERROR,
        LogLevel.SEVERE,
      ],
      timeStampFormat: TimeStampFormat.TIME_FORMAT_READABLE,
      directoryStructure: DirectoryStructure.FOR_DATE,
      logTypesEnabled: ["device", "network", "errors"],
      logFileExtension: LogFileExtension.LOG,
      logsWriteDirectoryName: "MyLogs",
      logsExportDirectoryName: "MyLogs/Exported",
      debugFileOperations: true,
      isDebuggable: true,
      logsRetentionPeriodInDays: 14,
      zipsRetentionPeriodInDays: 3,
      autoDeleteZipOnExport: false,
      autoClearLogs: true,
      enabled: true,
    );
  }

  FlutterError.onError = (FlutterErrorDetails details) {
    if (kDebugMode) {
      FlutterError.dumpErrorToConsole(details);
    } else {
      FlutterError.presentError(details);
      if (!kIsWeb) {
        FlutterLogs.logThis(
          tag: 'MyApp',
          subTag: 'Caught an exception.',
          logMessage: details.exceptionAsString(),
          level: LogLevel.ERROR,
        );
      }
    }
  };
  if (kReleaseMode) {
    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      if (!kIsWeb) {
        FlutterLogs.logThis(
          tag: 'MyApp',
          subTag: 'Caught an exception.',
          logMessage: '${error.toString()}\nStacktrace: ${stack.toString()} ',
          level: LogLevel.ERROR,
        );
      }
      return true;
    };
  }

  FreezeProbe.phase('main:prefs');
  final sharedPreferences = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(),
  );

  FreezeProbe.phase('main:dirs');
  await LocalDataManager.init();
  FreezeProbe.phase('main:assets');
  await AssetService.init();

  // Hive.init antes del ProviderContainer para que ConfigManager no dependa
  // del orden con Favorites. En web hive_ce usa IndexedDB y el path se ignora.
  FreezeProbe.phase('main:hive');
  Hive.init(kIsWeb ? null : LocalDataManager.local.path);

  // Migración única desde SharedPreferences (sin prefijo `flutter.`); las
  // prefs no se borran ⇒ rollback para versiones viejas.
  FreezeProbe.phase('main:box');
  final configBox = await Hive.openBox<dynamic>('config');
  FreezeProbe.phase('main:migrate');
  await ConfigManager.migrateFromPreferences(configBox, sharedPreferences);

  FreezeProbe.phase('main:fav');
  final favoritesManager = FavoritesManager();
  await favoritesManager.init();

  FreezeProbe.phase('main:news');
  final operatorNewsStore = OperatorNewsStore();
  await operatorNewsStore.init();

  FreezeProbe.phase('main:plans');
  final materialPlanStore = MaterialPlanStore();
  await materialPlanStore.init();

  FreezeProbe.phase('main:storyProgress');
  final storyProgressStore = StoryProgressStore();
  await storyProgressStore.init();

  FreezeProbe.phase('main:account');
  final accountStore = AccountStore();
  await accountStore.init();

  FreezeProbe.phase('main:container');
  final providerContainer = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(sharedPreferences),
      favoritesManagerProvider.overrideWithValue(favoritesManager),
      configBoxProvider.overrideWithValue(configBox),
      operatorNewsStoreProvider.overrideWithValue(operatorNewsStore),
      materialPlanStoreProvider.overrideWithValue(materialPlanStore),
      storyProgressStoreProvider.overrideWithValue(storyProgressStore),
      accountStoreProvider.overrideWithValue(accountStore),
    ],
  );

  FreezeProbe.phase('main:notif');
  final notificationService = providerContainer.read(notificationProvider);
  await notificationService.initNotifications();

  WidgetsBinding.instance.platformDispatcher.onPlatformBrightnessChanged = () {
    WidgetsBinding.instance.handlePlatformBrightnessChanged();
    providerContainer.read(contextProvider.notifier).update(
          ContextData(
            brightness:
                WidgetsBinding.instance.platformDispatcher.platformBrightness,
          ),
        );
  };

  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  // Que la URL refleje los pushes imperativos (ficha, recruitment y
  // sub-páginas More). go_router 17 lo trae en false: sin esto, F5 con la
  // ficha abierta volvía al grid. Esas rutas están declaradas como hermanas
  // top-level, así que F5 las matchea declarativamente.
  GoRouter.optionURLReflectsImperativeAPIs = true;

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      systemNavigationBarColor: Color.fromRGBO(0, 0, 0, 0.01),
      systemNavigationBarContrastEnforced: false,
      systemNavigationBarDividerColor: Colors.transparent,
    ),
  );

  FreezeProbe.phase('main:runApp');
  runApp(
    UncontrolledProviderScope(
      container: providerContainer,
      child: const App(),
    ),
  );
  FreezeProbe.phase('main:runApp-done');
}
