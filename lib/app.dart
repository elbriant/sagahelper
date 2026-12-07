import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sagahelper/components/skeleton/bottom_nav_bar.dart';
import 'package:sagahelper/components/skeleton/chrome_metrics.dart';
import 'package:sagahelper/components/skeleton/chrome_state.dart';
import 'package:sagahelper/components/skeleton/gamedata_bootstrap.dart';
import 'package:sagahelper/components/skeleton/global_notifier.dart';
import 'package:sagahelper/components/skeleton/global_offline_notifier.dart';
import 'package:sagahelper/core/account/account_routes.dart';
import 'package:sagahelper/core/freeze_probe.dart';
import 'package:sagahelper/core/stories/story_routes.dart';
import 'package:sagahelper/core/navigation_service.dart';
import 'package:sagahelper/core/web_background.dart';
import 'package:sagahelper/pages/settings/about_page.dart';
import 'package:sagahelper/pages/settings/appearance_page.dart';
import 'package:sagahelper/pages/settings/datamanager_page.dart';
import 'package:sagahelper/pages/account/account_inventory_page.dart';
import 'package:sagahelper/pages/account/account_operator_info_route.dart';
import 'package:sagahelper/pages/account/account_player_search_page.dart';
import 'package:sagahelper/pages/account/account_roster_page.dart';
import 'package:sagahelper/pages/settings/settings_page.dart';
import 'package:sagahelper/pages/stories/stories_page.dart';
import 'package:sagahelper/pages/stories/story_extra_page.dart';
import 'package:sagahelper/pages/stories/story_group_page.dart';
import 'package:sagahelper/pages/stories/story_reader_page.dart';
import 'package:sagahelper/pages/tools/recruitment_page.dart';
import 'package:sagahelper/providers/config_provider.dart';
import 'package:sagahelper/providers/tasker_provider.dart';
import 'package:sagahelper/routes/entity_info_route.dart';
import 'package:sagahelper/routes/entities_route.dart';
import 'package:sagahelper/routes/home_route.dart';
import 'package:sagahelper/routes/info_route.dart';
import 'package:sagahelper/routes/items_route.dart';
import 'package:sagahelper/routes/materials_route.dart';
import 'package:sagahelper/routes/operator_info_route.dart';
import 'package:sagahelper/routes/operators_route.dart';
import 'package:sagahelper/routes/settings_route.dart';
import 'package:sagahelper/routes/tools_route.dart';

final _router = GoRouter(
  navigatorKey: NavigationService.rootNavigatorKey,
  initialLocation: '/home',
  redirect: (context, state) => state.uri.path == '/' ? '/home' : null,
  routes: [
    // Los banners globales viven por encima del Navigator (`_GlobalChrome`),
    // no dentro del shell, para que las rutas del root nav no los tapen.
    StatefulShellRoute.indexedStack(
      builder: (
        BuildContext context,
        GoRouterState state,
        StatefulNavigationShell navigationShell,
      ) {
        return Scaffold(
          extendBody: true,
          body: AnnotatedRegion<SystemUiOverlayStyle>(
            value: const SystemUiOverlayStyle(
              systemNavigationBarColor: Color.fromRGBO(0, 0, 0, 0.01),
              systemNavigationBarContrastEnforced: false,
              systemNavigationBarDividerColor: Colors.transparent,
            ),
            child: Scaffold(
              extendBody: true,
              body: navigationShell,
              bottomNavigationBar: BottomNavBar(
                selectedIndex: navigationShell.currentIndex,
                onDestinationSelected: (index) =>
                    navigationShell.goBranch(index ?? 0),
              ),
            ),
          ),
        );
      },
      branches: [
        StatefulShellBranch(
          // Home dispara la comprobación/descarga de gamedata: sin preload un
          // deep link a otra pestaña dejaría un perfil nuevo sin archivos.
          preload: true,
          routes: [
            GoRoute(
              path: '/home',
              builder: (context, state) => const HomePage(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/operators',
              builder: (context, state) => const OperatorsPage(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/extra',
              builder: (context, state) => const InfoPage(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/tools',
              builder: (context, state) => const ToolsPage(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/more',
              builder: (context, state) => const SettingsPage(),
            ),
          ],
        ),
      ],
    ),
    // Rutas detail hermanas del shell: cubren la pill y un F5 sobre la URL
    // las renderiza solas, sin shell.
    GoRoute(
      path: '/operators/:id',
      builder: (context, state) => OperatorInfoRoute(
        operatorId: state.pathParameters['id']!,
        tab: state.uri.queryParameters['tab'] ?? '',
      ),
    ),
    GoRoute(
      path: '/tools/recruitment',
      builder: (context, state) => const RecruitmentPage(),
    ),
    GoRoute(
      path: kStoriesRoute,
      builder: (context, state) => const StoriesPage(),
    ),
    GoRoute(
      path: '$kStoriesRoute/other',
      builder: (context, state) => StoryExtraPage(
        folderKey: state.uri.queryParameters['folder'] ?? '',
      ),
    ),
    GoRoute(
      path: '$kStoriesRoute/group/:group',
      builder: (context, state) => StoryGroupPage(
        groupId: state.pathParameters['group']!,
      ),
    ),
    GoRoute(
      path: '$kStoriesRoute/read',
      builder: (context, state) => StoryReaderPage(
        partId: state.uri.queryParameters['part'] ?? '',
      ),
    ),
    GoRoute(
      path: '/extra/items',
      builder: (context, state) => const ItemsPage(),
    ),
    GoRoute(
      path: '/extra/entities',
      builder: (context, state) => const EntitiesPage(),
    ),
    GoRoute(
      path: '/extra/entities/:id',
      builder: (context, state) => EntityInfoRoute(
        entityId: state.pathParameters['id']!,
      ),
    ),
    GoRoute(
      path: '/tools/materials',
      builder: (context, state) => const MaterialsPage(),
    ),
    GoRoute(
      path: kAccountRosterRoute,
      builder: (context, state) => const AccountRosterPage(),
    ),
    GoRoute(
      path: '$kAccountRosterRoute/:id',
      builder: (context, state) => AccountOperatorInfoRoute(
        operatorId: state.pathParameters['id']!,
      ),
    ),
    GoRoute(
      path: kAccountInventoryRoute,
      builder: (context, state) => const AccountInventoryPage(),
    ),
    GoRoute(
      path: kAccountPlayersRoute,
      builder: (context, state) => const AccountPlayerSearchPage(),
    ),
    GoRoute(
      path: '/more/settings',
      builder: (context, state) => const SettingsSettings(),
    ),
    GoRoute(
      path: '/more/appearance',
      builder: (context, state) => const AppearanceSettings(),
    ),
    GoRoute(
      path: '/more/datamanager',
      builder: (context, state) => const DataSettings(),
    ),
    GoRoute(
      path: '/more/about',
      builder: (context, state) => const AboutSettings(),
    ),
  ],
  onException: (context, state, router) => router.go('/operators'),
);

class App extends ConsumerStatefulWidget {
  const App({super.key});

  @override
  ConsumerState<App> createState() => _AppState();
}

class _AppState extends ConsumerState<App> {
  bool _buildLogged = false;

  @override
  Widget build(BuildContext context) {
    if (!_buildLogged) {
      _buildLogged = true;
      FreezeProbe.phase('app:build1');
    }
    final currentTheme = ref.watch(configProvider.select((p) => p.customTheme));
    final pureDark =
        ref.watch(configProvider.select((p) => p.usePureDarkTheme));
    final themeMode = ref.watch(configProvider.select((p) => p.themeMode));

    return GamedataBootstrap(
      child: MaterialApp.router(
        theme: currentTheme.themeLight,
        darkTheme: currentTheme.getDarkMode(pureDark),
        themeMode: themeMode,
        routerConfig: _router,
        // Los banners globales viven aquí, por encima del Navigator: dentro
        // del shell los taparía cualquier ruta empujada al root nav.
        builder: (context, child) => _WebBackgroundSync(
          child: _GlobalChrome(child: child ?? const SizedBox.shrink()),
        ),
      ),
    );
  }
}

/// Chrome global por encima del Navigator: banner offline + banner de tareas.
///
/// Solo el primer banner de la pila incluye `MediaQuery.padding.top`; el
/// contenido de debajo no debe volver a reservar el notch.
class _GlobalChrome extends ConsumerWidget {
  const _GlobalChrome({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool taskerActive =
        ref.watch(taskerProvider.select((t) => t.isActive));
    final bool offlineBanner = ref.watch(offlineBannerVisibleProvider);

    // El hueco del notch debe animarse con la misma duración/curva que el
    // banner o el contenido salta a mitad de la transición; por eso se usa un
    // padding animado en vez de MediaQuery.removePadding.
    final double topInset = MediaQuery.paddingOf(context).top;

    // ValueNotifier (no provider): las páginas fullscreen lo tocan desde
    // initState/dispose, donde el ref de Riverpod no es fiable.
    return ValueListenableBuilder<bool>(
      valueListenable: fullscreenRouteNotifier,
      builder: (BuildContext context, bool fullscreen, Widget? _) {
        final bool anyBanner = !fullscreen && (taskerActive || offlineBanner);
        return Material(
          // Sin un Material ancestro el banner perdería DefaultTextStyle/
          // IconTheme (tipografía e iconos sin estilo). `transparency` no
          // pinta superficie.
          type: MaterialType.transparency,
          child: Column(
            children: [
              if (!fullscreen) ...[
                const GlobalOfflineNotifier(),
                GlobalNotifier(includeStatusBarInset: !offlineBanner),
              ],
              Expanded(
                child: fullscreen
                    // Fullscreen: sin banners y sin tocar los insets (la
                    // página recibe el alto completo desde el primer frame).
                    ? child
                    : TweenAnimationBuilder<double>(
                        tween: Tween<double>(end: anyBanner ? 0 : topInset),
                        duration: kBannerAnimationDuration,
                        curve: kBannerAnimationCurve,
                        child: child,
                        builder: (
                          BuildContext context,
                          double top,
                          Widget? child,
                        ) {
                          final MediaQueryData mq = MediaQuery.of(context);
                          return MediaQuery(
                            data: mq.copyWith(
                              padding: mq.padding.copyWith(top: top),
                            ),
                            child: child!,
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Mantiene la variable CSS `--bg` (`web/index.html`) sincronizada con el
/// `scaffoldBackgroundColor` del tema efectivo, para que la transparencia de
/// las transiciones de ruta no destape un color equivocado.
///
/// Se monta en el `builder` de `MaterialApp.router`, dentro de `AnimatedTheme`:
/// cada cambio de tema notifica `didChangeDependencies`. La escritura se
/// pospone a `addPostFrameCallback` y se omite si el color no cambió. En
/// nativo es no-op.
class _WebBackgroundSync extends StatefulWidget {
  const _WebBackgroundSync({this.child});

  final Widget? child;

  @override
  State<_WebBackgroundSync> createState() => _WebBackgroundSyncState();
}

class _WebBackgroundSyncState extends State<_WebBackgroundSync> {
  /// Último color sincronizado o programado: evita reescribir el DOM.
  Color? _syncedColor;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final Color color = Theme.of(context).scaffoldBackgroundColor;
    if (color == _syncedColor) return;
    _syncedColor = color;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setWebAppBackground(_cssHexColor(color));
    });
  }

  @override
  Widget build(BuildContext context) => widget.child ?? const SizedBox.shrink();
}

String _cssHexColor(Color color) =>
    '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
