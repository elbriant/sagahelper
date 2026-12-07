import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:sagahelper/components/custom_tabbar.dart';
import 'package:sagahelper/components/shimmer.dart';
import 'package:sagahelper/components/shimmer_loading_mask.dart';
import 'package:sagahelper/components/stored_image.dart';
import 'package:sagahelper/components/traslucent_ui.dart';
import 'package:sagahelper/core/global_data.dart';
import 'package:sagahelper/core/responsive.dart';
import 'package:sagahelper/models/config/local_data_manager.dart';
import 'package:sagahelper/models/operator.dart';
import 'package:sagahelper/pages/operator/archive_page.dart';
import 'package:sagahelper/pages/operator/art_page.dart';
import 'package:sagahelper/pages/operator/voice_page.dart';
import 'package:sagahelper/providers/config_provider.dart';
import 'package:sagahelper/providers/operator_color_provider.dart';
import 'package:sagahelper/providers/operator_info_route_provider.dart';
import 'package:sagahelper/utils/misc.dart' show goBackOr;

/// Back de la ficha: con deep link la ficha puede ser la única ruta del root
/// nav (F5 directo), donde `Navigator.pop` dejaría la pantalla en blanco.
void fichaGoBack(BuildContext context) {
  final String fallback = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(operatorInfoBackRouteProvider);
  goBackOr(context, fallback);
}

/// Ancho máximo del contenido de la ficha en ventanas no-compactas
/// (`kWideContentCap` ≥1200; 900 por debajo). Compartido por los dos
/// skeletons para que no diverjan.
double operatorInfoContentCap(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= 1200 ? kWideContentCap : 900;

/// Grupo de la pestaña secundaria en no-compacto, replicando el
/// `TabBar.secondary` real. Compartido por los dos skeletons de la ficha.
Widget skeletonWideSecondaryTabs() {
  Widget tabBlock() => Container(
        margin: const EdgeInsets.only(bottom: 2.0),
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: BorderRadius.circular(8.0),
        ),
        width: 62,
        height: 20,
      );

  return Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 640),
      child: Column(
        children: [
          ShimmerLoadingMask(
            child: Row(
              children: [
                Expanded(child: Center(child: tabBlock())),
                Expanded(child: Center(child: tabBlock())),
              ],
            ),
          ),
          const Divider(),
        ],
      ),
    ),
  );
}

/// Píldora inferior de la ficha en no-compacto: misma forma que
/// `CustomTabBar` en vez de la barra negra a todo el ancho. Compartida por los
/// dos skeletons.
class SkeletonBottomPill extends StatelessWidget {
  const SkeletonBottomPill({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 12),
      child: Center(
        // Con heightFactor la altura es la de la píldora; sin él, Center se
        // estira al alto del slot y la píldora quedaría a media pantalla.
        heightFactor: 1.0,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ShimmerLoadingMask(
            child: Container(
              width: double.infinity,
              height: 46,
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(24),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<Widget> buildOperatorInfo(
  operator, {
  int initialTabIndex = 0,
  Widget? accountBanner,
  Object? heroTag,
}) async {
  await Future.delayed(const Duration(milliseconds: 300));
  return OperatorInfo(
    key: Key('${operator.id}completed'),
    operator: operator,
    initialTabIndex: initialTabIndex,
    accountBanner: accountBanner,
    heroTag: heroTag,
  );
}

/// Retrasa la ficha real para que el Hero del avatar complete el vuelo sin
/// competir con el trabajo pesado del primer build.
class OperatorInfoSkeletonPage extends StatelessWidget {
  final Operator operator;

  /// Sub-pestaña inicial (`?tab=art|voice`): 0 Archive, 1 Art, 2 Voice.
  final int initialTabIndex;

  /// Banner de cuenta opcional dentro de Archive.
  final Widget? accountBanner;

  /// Tag del Hero; el roster de cuenta usa un namespace distinto.
  final Object? heroTag;

  const OperatorInfoSkeletonPage({
    super.key,
    required this.operator,
    this.initialTabIndex = 0,
    this.accountBanner,
    this.heroTag,
  });

  @override
  Widget build(BuildContext context) {
    final backColor = Theme.of(context).colorScheme.surfaceContainer;
    final frontColor = Theme.of(context).colorScheme.surfaceContainerHighest;

    final shimmerGradient = LinearGradient(
      colors: [
        backColor,
        frontColor,
        backColor,
      ],
      stops: [
        0.1,
        0.3,
        0.4,
      ],
      begin: const Alignment(-1.0, -0.3),
      end: const Alignment(1.0, 0.3),
      tileMode: TileMode.clamp,
    );

    return Shimmer(
      linearGradient: shimmerGradient,
      child: FutureBuilder(
        future: buildOperatorInfo(
          operator,
          initialTabIndex: initialTabIndex,
          accountBanner: accountBanner,
          heroTag: heroTag,
        ),
        builder: (context, snapshot) {
          return AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: snapshot.hasData
                ? snapshot.data!
                : OperatorInfoPlaceholder(
                    key: Key('${operator.id}unfinished'),
                    operator: operator,
                    heroTag: heroTag,
                  ),
          );
        },
      ),
    );
  }
}

class OperatorInfo extends ConsumerWidget {
  const OperatorInfo({
    super.key,
    required this.operator,
    this.initialTabIndex = 0,
    this.accountBanner,
    this.heroTag,
  });
  final Operator operator;

  /// Sub-pestaña inicial desde la query `?tab=` de `/operators/:id`.
  final int initialTabIndex;

  /// Banner de cuenta opcional dentro de Archive.
  final Widget? accountBanner;

  /// Tag del Hero; el roster de cuenta usa un namespace distinto.
  final Object? heroTag;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final translucent =
        ref.watch(configProvider.select((p) => p.useTranslucentUi));
    final operatorThemeAsync =
        ref.watch(operatorColorThemeProvider(operator.id));

    List<Tab> tabs = <Tab>[
      const Tab(text: 'Archive', icon: Icon(Icons.file_present)),
      const Tab(text: 'Art', icon: Icon(Icons.filter)),
      const Tab(text: 'Voice', icon: Icon(Icons.voice_chat)),
    ];

    Widget scaffold = DefaultTabController(
      length: tabs.length,
      initialIndex: initialTabIndex,
      child: Scaffold(
        extendBody: true,
        body: TabBarView(
          physics: const NeverScrollableScrollPhysics(),
          children: <Widget>[
            ArchivePage(
              operator,
              accountBanner: accountBanner,
              heroTag: heroTag,
            ),
            ArtPage(operator),
            VoicePage(operator),
          ],
        ),
        bottomNavigationBar: CustomTabBar(
          tabs: tabs,
          isTransparent: translucent,
        ),
      ),
    );

    final operatorTheme = operatorThemeAsync.value;
    if (operatorTheme != null) {
      final brightness = Theme.of(context).brightness;
      scaffold = Theme(
        data: operatorTheme.fromBrightness(brightness),
        child: scaffold,
      );
    }

    return scaffold;
  }
}

class OperatorInfoPlaceholder extends ConsumerWidget {
  final Operator operator;
  final Object? heroTag;
  const OperatorInfoPlaceholder({
    super.key,
    required this.operator,
    this.heroTag,
  });

  /// Rama compact: layout original de móvil.
  List<Widget> _compactSlivers(BuildContext context) {
    return [
      SliverList.list(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Container(
                          margin: const EdgeInsets.all(10.0),
                          decoration: BoxDecoration(
                            boxShadow: const <BoxShadow>[
                              BoxShadow(
                                color: Color.fromRGBO(0, 0, 0, 0.5),
                                offset: Offset(0, 8.0),
                                blurRadius: 10.0,
                              ),
                            ],
                            border: Border.all(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onPrimaryContainer,
                              width: 4.0,
                              style: BorderStyle.solid,
                            ),
                            color: const Color.fromARGB(255, 241, 241, 241),
                          ),
                          child: Hero(
                            tag: heroTag ?? operator.id,
                            child: StoredCustomImage(
                              filename:
                                  operatorAvatarCacheFilename(operator.id),
                              type: CacheType.operatorAvatar,
                              fit: BoxFit.fitWidth,
                              placeholderColorBlendMode: BlendMode.modulate,
                              placeholderColor: Colors.transparent,
                              placeholderFit: BoxFit.fitWidth,
                              placeholder: const AssetImage(
                                'assets/placeholders/avatar.png',
                              ),
                              imageUrl: operatorAvatarUrl(operator.id),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const Expanded(child: SizedBox()),
                  ],
                ),
                ShimmerLoadingMask(
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          margin: const EdgeInsets.only(bottom: 2.0),
                          decoration: BoxDecoration(
                            color: Colors.black,
                            borderRadius: BorderRadius.circular(16.0),
                          ),
                          width: 128,
                          height: 14,
                        ),
                        Container(
                          margin: const EdgeInsets.only(bottom: 2.0),
                          decoration: BoxDecoration(
                            color: Colors.black,
                            borderRadius: BorderRadius.circular(16.0),
                          ),
                          width: double.maxFinite,
                          height: 14,
                        ),
                        Container(
                          margin: const EdgeInsets.only(bottom: 2.0),
                          decoration: BoxDecoration(
                            color: Colors.black,
                            borderRadius: BorderRadius.circular(16.0),
                          ),
                          width: 86,
                          height: 14,
                        ),
                        Container(
                          margin: const EdgeInsets.only(bottom: 2.0),
                          decoration: BoxDecoration(
                            color: Colors.black,
                            borderRadius: BorderRadius.circular(16.0),
                          ),
                          width: double.maxFinite,
                          height: 14,
                        ),
                        Container(
                          margin: const EdgeInsets.only(bottom: 2.0),
                          decoration: BoxDecoration(
                            color: Colors.black,
                            borderRadius: BorderRadius.circular(16.0),
                          ),
                          width: 64,
                          height: 14,
                        ),
                      ],
                    ),
                  ),
                ),
                ShimmerLoadingMask(
                  child: Wrap(
                    spacing: 8.0,
                    alignment: WrapAlignment.center,
                    children: [
                      Container(
                        margin: const EdgeInsets.only(bottom: 2.0),
                        decoration: BoxDecoration(
                          color: Colors.black,
                          borderRadius: BorderRadius.circular(8.0),
                        ),
                        width: 82,
                        height: 34,
                      ),
                      Container(
                        margin: const EdgeInsets.only(bottom: 2.0),
                        decoration: BoxDecoration(
                          color: Colors.black,
                          borderRadius: BorderRadius.circular(8.0),
                        ),
                        width: 82,
                        height: 34,
                      ),
                      Container(
                        margin: const EdgeInsets.only(bottom: 2.0),
                        decoration: BoxDecoration(
                          color: Colors.black,
                          borderRadius: BorderRadius.circular(8.0),
                        ),
                        width: 82,
                        height: 34,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          ShimmerLoadingMask(
            child: Row(
              children: [
                Expanded(
                  child: Center(
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 2.0),
                      decoration: BoxDecoration(
                        color: Colors.black,
                        borderRadius: BorderRadius.circular(8.0),
                      ),
                      width: 62,
                      height: 20,
                    ),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 2.0),
                      decoration: BoxDecoration(
                        color: Colors.black,
                        borderRadius: BorderRadius.circular(8.0),
                      ),
                      width: 62,
                      height: 20,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(),
          const SizedBox(height: 20),
        ],
      ),
      SliverToBoxAdapter(
        child: ShimmerLoadingMask(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                margin: const EdgeInsets.only(
                  bottom: 8.0,
                  left: 28.0,
                  top: 8.0,
                ),
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(8.0),
                ),
                width: 82,
                height: 46,
              ),
              Container(
                margin: const EdgeInsets.symmetric(
                  vertical: 8.0,
                  horizontal: 28.0,
                ),
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(8.0),
                ),
                width: double.maxFinite,
                height: 100,
              ),
            ],
          ),
        ),
      ),
    ];
  }

  /// Rama no-compacta: replica la geometría real de la ficha (cabecera
  /// acotada, avatar a 250 con el `Hero` dentro para que el vuelo no salte,
  /// pestaña secundaria centrada a 640). Sin `Column(stretch)` ni
  /// `double.maxFinite`: los anchos los acotan los `ConstrainedBox`.
  List<Widget> _wideSlivers(BuildContext context) {
    Widget line(double width) => Container(
          margin: const EdgeInsets.only(bottom: 2.0),
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(16.0),
          ),
          width: width,
          height: 14,
        );

    Widget chip() => Container(
          margin: const EdgeInsets.only(bottom: 2.0),
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(8.0),
          ),
          width: 82,
          height: 34,
        );

    return [
      SliverList.list(
        children: [
          Center(
            child: ConstrainedBox(
              constraints:
                  BoxConstraints(maxWidth: operatorInfoContentCap(context)),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Misma cadena padding 8 + margen 10 que la ficha real
                    // (imagen 214, caja 250).
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 250),
                      child: Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Container(
                          margin: const EdgeInsets.all(10.0),
                          width: double.infinity,
                          decoration: BoxDecoration(
                            boxShadow: const <BoxShadow>[
                              BoxShadow(
                                color: Color.fromRGBO(0, 0, 0, 0.5),
                                offset: Offset(0, 8.0),
                                blurRadius: 10.0,
                              ),
                            ],
                            border: Border.all(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onPrimaryContainer,
                              width: 4.0,
                              style: BorderStyle.solid,
                            ),
                            color: const Color.fromARGB(255, 241, 241, 241),
                          ),
                          child: Hero(
                            tag: heroTag ?? operator.id,
                            child: StoredCustomImage(
                              filename:
                                  operatorAvatarCacheFilename(operator.id),
                              type: CacheType.operatorAvatar,
                              fit: BoxFit.fitWidth,
                              placeholderColorBlendMode: BlendMode.modulate,
                              placeholderColor: Colors.transparent,
                              placeholderFit: BoxFit.fitWidth,
                              placeholder: const AssetImage(
                                'assets/placeholders/avatar.png',
                              ),
                              imageUrl: operatorAvatarUrl(operator.id),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 720),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ShimmerLoadingMask(
                              child: Padding(
                                padding: const EdgeInsets.all(12.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    line(128),
                                    line(double.infinity),
                                    line(86),
                                    line(double.infinity),
                                    line(64),
                                  ],
                                ),
                              ),
                            ),
                            ShimmerLoadingMask(
                              child: Wrap(
                                spacing: 8.0,
                                alignment: WrapAlignment.center,
                                children: [
                                  chip(),
                                  chip(),
                                  chip(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          skeletonWideSecondaryTabs(),
          const SizedBox(height: 20),
        ],
      ),
      SliverToBoxAdapter(child: _wideBody(context)),
    ];
  }

  /// Cuerpo no-compacto: columna única hasta 1200; por encima, dos columnas
  /// separadas 24 px con tope `kWideContentCap`.
  Widget _wideBody(BuildContext context) {
    List<Widget> blocks() => [
          Container(
            margin: const EdgeInsets.symmetric(vertical: 8.0),
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.circular(8.0),
            ),
            width: 82,
            height: 46,
          ),
          Container(
            margin: const EdgeInsets.symmetric(vertical: 8.0),
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.circular(8.0),
            ),
            width: double.infinity,
            height: 100,
          ),
        ];

    if (MediaQuery.sizeOf(context).width < 1200) {
      return Center(
        child: ConstrainedBox(
          constraints:
              BoxConstraints(maxWidth: operatorInfoContentCap(context)),
          child: ShimmerLoadingMask(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: blocks(),
            ),
          ),
        ),
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: operatorInfoContentCap(context)),
        child: ShimmerLoadingMask(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: blocks(),
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: blocks(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final translucent =
        ref.watch(configProvider.select((p) => p.useTranslucentUi));

    final List<Widget> contentSlivers =
        context.isCompact ? _compactSlivers(context) : _wideSlivers(context);

    return Scaffold(
      extendBody: true,
      body: CustomScrollView(
        slivers: [
          SliverAppBar.medium(
            flexibleSpace: ConditionalTranslucentWidget(
              conditional: translucent,
              child: FlexibleSpaceBar(
                title: Text(operator.name),
                titlePadding: const EdgeInsets.only(
                  left: 72.0,
                  bottom: 16.0,
                  right: 32.0,
                ),
              ),
            ),
            backgroundColor: Theme.of(context)
                .colorScheme
                .surfaceContainer
                .withValues(alpha: translucent ? 0 : 0.5),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => fichaGoBack(context),
            ),
            actions: [
              MenuAnchor(
                menuChildren: [],
                builder: (
                  BuildContext context,
                  MenuController controller,
                  Widget? child,
                ) {
                  return IconButton(
                    onPressed: () {},
                    icon: const Icon(Icons.more_horiz),
                  );
                },
              ),
            ],
          ),
          ...contentSlivers,
        ],
      ),
      bottomNavigationBar: context.isCompact
          ? ShimmerLoadingMask(
              child: Container(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.paddingOf(context).bottom,
                ),
                width: MediaQuery.sizeOf(context).width,
                height: 128,
                decoration: const BoxDecoration(
                  color: Colors.black,
                ),
              ),
            )
          : const SkeletonBottomPill(),
    );
  }
}
