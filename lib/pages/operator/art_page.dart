import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:io';
import 'dart:math' as math;

import 'package:carousel_slider/carousel_slider.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flowder/flowder.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';
import 'package:sagahelper/components/stored_image.dart';
import 'package:sagahelper/components/styled_buttons.dart';
import 'package:sagahelper/components/traslucent_ui.dart';
import 'package:sagahelper/core/account/skin_ownership.dart';
import 'package:sagahelper/core/cached_image_provider.dart';
import 'package:sagahelper/core/app_sheet.dart';
import 'package:sagahelper/core/global_data.dart';
import 'package:sagahelper/components/skeleton/chrome_state.dart';
import 'package:sagahelper/core/navigation_service.dart';
import 'package:sagahelper/core/responsive.dart';
import 'package:sagahelper/core/snack_bar_service.dart';
import 'package:sagahelper/core/user_download.dart';
import 'package:sagahelper/models/config/local_data_manager.dart';
import 'package:sagahelper/models/account/account_operator.dart';
import 'dart:developer' as dev;
import 'package:sagahelper/models/operator.dart';
import 'package:sagahelper/core/notification_service.dart';
import 'package:sagahelper/providers/account/account_provider.dart';
import 'package:sagahelper/providers/config_provider.dart';
import 'package:sagahelper/providers/connectivity_provider.dart';
import 'package:sagahelper/providers/style_provider.dart';
import 'package:sagahelper/pages/operator/skeleton.dart' show fichaGoBack;
import 'package:sagahelper/utils/extensions.dart';
import 'package:styled_text/styled_text.dart';

enum ChibiMode { back, front, build }

class ArtPage extends ConsumerStatefulWidget {
  final Operator operator;
  const ArtPage(this.operator, {super.key});

  @override
  ConsumerState<ArtPage> createState() => _ArtPageState();
}

class _ArtPageState extends ConsumerState<ArtPage> {
  int selectedIndex = 0;
  bool chibimode = false;
  bool hasDynamicArt = false;
  bool dynamicArt = false;
  final CarouselSliderController carouselController =
      CarouselSliderController();
  final PageController _pageController = PageController();

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void changeOpSkin(int index) {
    selectedIndex = index;
    if (widget.operator.skinsList[selectedIndex]["dynIllustId"] != null &&
        hasDynamicArt == false) {
      setState(() {
        hasDynamicArt = true;
      });
    } else if (widget.operator.skinsList[selectedIndex]["dynIllustId"] ==
            null &&
        hasDynamicArt == true) {
      setState(() {
        hasDynamicArt = false;
      });
    }
    if (!chibimode) {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    }
  }

  String getImageLink(int index) {
    String opSkinId = (widget.operator.skinsList[index]['illustId'] as String)
        .replaceFirst('illust_', '');
    return '$kArtRepo/$opSkinId.png'.githubEncode();
  }

  ImageProvider _getImageProvider(int index) {
    final isConnected = ref.read(effectiveIsConnectedProvider);
    String opSkinId = (widget.operator.skinsList[index]['illustId'] as String)
        .replaceFirst('illust_', '');
    return cachedImageProvider(
      getImageLink(index),
      filename: '${widget.operator.id}_$opSkinId.png',
      type: CacheType.operatorArt,
      connected: isConnected,
    );
  }

  void showDynamicSkin() {
    SnackBarService.showSnackBar('dynamic art not supported yet');
  }

  void fullscreen() {
    Navigator.push(
      NavigationService.rootNavigatorKey.currentContext ?? context,
      MaterialPageRoute(
        builder: (context) => FullscreenArtsPage(
          _getImageProvider(selectedIndex),
          selectedIndex: selectedIndex,
          chibi: chibimode,
        ),
      ),
    );
  }

  void chibify() {
    setState(() {
      chibimode = !chibimode;
    });
  }

  void downloadArt() async {
    if (!ref.read(effectiveIsConnectedProvider)) {
      SnackBarService.showSnackBar(
        'No internet connection',
        type: SnackBarType.failure,
      );
      return;
    }

    final String skin =
        (widget.operator.skinsList[selectedIndex]['illustId'] as String)
            .replaceFirst('illust_', '');
    // La URL con subcarpeta ('$kArtRepo/${operator.id}/...') da 404 en
    // sagapi-assets; se descarga la misma URL que se muestra en pantalla.
    final String link = getImageLink(selectedIndex);

    if (kIsWeb) {
      // Web: Blob + <a download>; no hay filesystem, DeviceInfo, permisos ni
      // notificaciones nativas.
      final bool ok = await saveUrlToDownloads(link, '$skin.png');
      SnackBarService.showSnackBar(
        ok ? '$skin.png saved' : 'Download failed',
        type: ok ? SnackBarType.success : SnackBarType.failure,
      );
      return;
    }

    // Android 29+ no necesita permiso de almacenamiento para medios
    // compartidos; las versiones anteriores sí.
    var sdkApi = (await DeviceInfoPlugin().androidInfo).version.sdkInt;
    if (sdkApi < 29) {
      Permission.storage.request();
    }

    final notificationService = ref.read(notificationProvider);
    final int id = notificationService.getUniqueId();
    final String path = LocalDataManager.download.path;

    notificationService.showDownloadNotification(
      title: 'Downloading',
      body: 'downloading image',
      id: id,
      ongoing: true,
      indeterminate: true,
    );

    final downloaderUtils = DownloaderUtils(
      progressCallback: (current, total) {
        final progress = (current / total) * 100;
        notificationService.showDownloadNotification(
          title: 'Downloading',
          body: skin,
          id: id,
          ongoing: true,
          indeterminate: false,
          progress: progress.round(),
        );
      },
      file: File('$path/$skin.png'),
      progress: ProgressImplementation(),
      onDone: () async {
        await notificationService.flutterLocalNotificationsPlugin.cancel(id);
        notificationService.showDownloadNotification(
          title: 'Downloaded',
          body: '$skin finished',
          id: id,
          ongoing: false,
        );
        downloadsBackgroundCores.remove(id.toString());
      },
      deleteOnCancel: true,
      onError: (e) => dev.log('error: $e'),
    );

    DownloaderCore core = await Flowder.download(link, downloaderUtils);
    downloadsBackgroundCores[id.toString()] = core;
  }

  void showSkinInfo() async {
    await showModalBottomSheet<void>(
      constraints: appSheetConstraints(context),
      enableDrag: true,
      showDragHandle: true,
      isScrollControlled: true,
      context: context,
      builder: (BuildContext sheetContext) {
        return Consumer(
          builder: (context, ref, child) {
            final Map skinInfo = widget.operator.skinsList[selectedIndex];
            final Map<String, StyledTextTagBase> tags =
                ref.watch(styleProvider).tagsAsArknights;
            return SafeArea(
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 8.0,
                    horizontal: 24.0,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      skinInfo["displaySkin"]["skinName"] != null
                          ? Text(
                              skinInfo["displaySkin"]["skinName"],
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                              textScaler: const TextScaler.linear(1.5),
                            )
                          : Text(
                              skinInfo["displaySkin"]["skinGroupName"],
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                              textScaler: const TextScaler.linear(1.5),
                            ),
                      skinInfo["skinId"] != null
                          ? Text(
                              skinInfo["skinId"],
                              style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurface
                                    .withValues(alpha: 0.7),
                                fontStyle: FontStyle.italic,
                              ),
                            )
                          : null,
                      const SizedBox(height: 20),
                      skinInfo["displaySkin"]["modelName"] != null
                          ? Text(
                              'Model: ${skinInfo["displaySkin"]["modelName"]}',
                            )
                          : null,
                      skinInfo["displaySkin"]["drawerList"] != null
                          ? Text(
                              'Drawer: ${(skinInfo["displaySkin"]["drawerList"] as List).join(', ')}',
                            )
                          : null,
                      skinInfo["displaySkin"]["skinGroupName"] != null
                          ? Text(
                              'Series: ${skinInfo["displaySkin"]["skinGroupName"]}',
                            )
                          : null,
                      const SizedBox(height: 20),
                      skinInfo["displaySkin"]["content"] != null
                          ? Container(
                              margin: const EdgeInsets.only(bottom: 10.0),
                              child: StyledText(
                                text: skinInfo["displaySkin"]["content"],
                                tags: tags,
                                style: TextStyle(
                                  color: skinInfo["displaySkin"]["skinName"] !=
                                          null
                                      ? Theme.of(context).colorScheme.secondary
                                      : null,
                                ),
                                async: true,
                              ),
                            )
                          : null,
                      skinInfo["displaySkin"]["usage"] != null
                          ? Container(
                              margin: const EdgeInsets.only(bottom: 10.0),
                              child: StyledText(
                                text: skinInfo["displaySkin"]["usage"],
                                tags: tags,
                                async: true,
                              ),
                            )
                          : null,
                      skinInfo["displaySkin"]["description"] != null
                          ? Container(
                              margin: const EdgeInsets.only(bottom: 10.0),
                              child: StyledText(
                                text: skinInfo["displaySkin"]["description"],
                                tags: tags,
                                style: const TextStyle(
                                  fontStyle: FontStyle.italic,
                                ),
                                async: true,
                              ),
                            )
                          : null,
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.max,
                        children: <Widget>[
                          IconButtonStyled(
                            icon: Icons.file_download_outlined,
                            label: 'Download image',
                            onTap: () {
                              Navigator.pop(sheetContext);
                              downloadArt();
                            },
                            selected: true,
                          ),
                        ],
                      ),
                    ].nullParser(),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// Gotchas de la receta:
  ///  - `iconColor` en vez de `foregroundColor`: `styleFrom` deriva el overlay
  ///    pulsado del `foregroundColor`, así que con `iconColor` se conserva el
  ///    overlay por defecto (primary) y el tono del icono sale igual.
  ///  - `minimumSize` junto a `fixedSize`: el mínimo por defecto del
  ///    OutlinedButton (64×40) recortaría el `fixedSize` en
  ///    `ButtonStyleButton`, así que ambos van a 44×44.
  ///  - `tapTargetSize: shrinkWrap`: sin él, el `_InputPadding` de M3 amplía
  ///    la caja a 48×48 y el spacing real entre botones deja de ser 10 px.
  ///  - `MaterialType.transparency` no proyecta sombra, así que el `BoxShadow`
  ///    va en el contenedor exterior.
  Widget _floatingArtButton({
    required bool translucentUi,
    required IconData icon,
    required VoidCallback onTap,
    bool active = false,
  }) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Container(
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          fixedSize: const Size(44, 44),
          minimumSize: const Size(44, 44),
          padding: EdgeInsets.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: const CircleBorder(),
          side: BorderSide(
            color: active ? colors.primary : colors.outline,
            width: active ? 2 : 1,
          ),
          backgroundColor: translucentUi
              ? colors.surfaceContainer.withValues(alpha: 0.5)
              : colors.surfaceContainer,
          iconColor: active ? colors.primary : colors.onSurface,
          // 24 px: paridad con el icono del AppBar compacto (el default M3
          // del OutlinedButton es 18).
          iconSize: 24,
        ),
        child: Icon(icon),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = ref.watch(accountSnapshotProvider);
    final Set<String> ownedSkins = snapshot?.ownedSkins ?? const <String>{};
    final bool accountMode = ref.watch(accountModeProvider);
    final AccountOperatorProgress? progress =
        ref.watch(accountOperatorProgressProvider);

    List<Widget> skinChildren =
        List.generate(widget.operator.skinsList.length, (int index) {
      final Map<String, dynamic> skin = widget.operator.skinsList[index];
      final String skinId =
          skin['skinId'] is String ? skin['skinId'] as String : '';
      final bool owned = !accountMode || progress == null
          ? false
          : accountOwnsSkin(
              skinId: skinId,
              operatorId: widget.operator.id,
              progress: progress,
              ownedSkins: ownedSkins,
            );
      final bool notOwned = accountMode && !owned;
      String avatarLink = '$kAvatarRepo/${skin['avatarId']}.png'.githubEncode();

      final bool isActive = !context.isCompact && index == selectedIndex;

      // Caja 80×80 explícita: sin `height` la altura la daba el hijo del Stack
      // y, con el placeholder 1×1 px, la miniatura colapsaba a 80×1 px.
      return Container(
        width: 80,
        height: 80,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isActive
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).colorScheme.secondary,
            strokeAlign: BorderSide.strokeAlignInside,
            width: isActive ? 2.5 : 1.5,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Stack(
            children: [
              // Reserva 80×80 para la miniatura: sin width/height, el
              // placeholder MemoryImage(kTransparentImage) (PNG 1×1 px) medía
              // 80×1 px mientras cargaba y en offline/error (ramas con
              // width/height null de stored_image.dart) quedaba permanente.
              StoredFadeInImage(
                imageUrl: avatarLink,
                filename: '${skin['avatarId']}.png',
                type: CacheType.operatorAvatar,
                width: 80,
                height: 80,
              ),
              if (notOwned)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 2.0),
                    color: Colors.black.withValues(alpha: 0.72),
                    child: const Text(
                      'Not owned',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 9.0,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              Positioned.fill(
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    onTap: () {
                      if (context.isCompact) {
                        // En compact manda el carrusel: onPageChanged llama a
                        // changeOpSkin; aquí solo se anima.
                        carouselController.animateToPage(
                          index,
                          curve: Curves.easeOutCubic,
                        );
                      } else {
                        // El rail no tiene carrusel que gestione el cambio: se
                        // actualiza selectedIndex y se repinta.
                        setState(() => changeOpSkin(index));
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    });

    final translucentUi =
        ref.watch(configProvider.select((p) => p.useTranslucentUi));

    final double topInset = MediaQuery.paddingOf(context).top;
    final double bottomInset = MediaQuery.paddingOf(context).bottom;
    final bool compact = context.isCompact;

    // La pill de pestañas (máx. 560 px, centrada) invade la banda x del rail
    // (right: 12 + 96 de ancho) por debajo de 776 px; su alto (72 px + 12 de
    // suelo) decide cuánto se levanta el pie del rail.
    final bool pillClash = MediaQuery.sizeOf(context).width < 776;

    // Ancho fijo (SizedBox 96): con constraints holgados los avatares se
    // saldrían del carril.
    final Widget skinRail = ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: ConditionalTranslucentWidget(
        conditional: translucentUi,
        sigma: 3,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: Theme.of(context)
                .colorScheme
                .surfaceDim
                .withValues(alpha: translucentUi ? 0.5 : 1),
          ),
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            children: skinChildren,
          ),
        ),
      ),
    );

    // Solo botones visibles: con `Visibility` quedarían gaps fantasma y el
    // spacing de 10 px se inserta únicamente entre ellos.
    final List<Widget> floatingActionButtons = [
      if (!chibimode)
        _floatingArtButton(
          translucentUi: translucentUi,
          icon: Icons.info_outline_rounded,
          onTap: () => showSkinInfo(),
        ),
      _floatingArtButton(
        translucentUi: translucentUi,
        icon: Icons.sync_alt_outlined,
        onTap: () => chibify(),
        active: chibimode,
      ),
      // Debe emparejar con el Hero 'button' de FullscreenArtsPage.
      Hero(
        tag: 'button',
        child: _floatingArtButton(
          translucentUi: translucentUi,
          icon: Icons.fullscreen,
          onTap: () => fullscreen(),
        ),
      ),
    ];
    final List<Widget> floatingActionRow = <Widget>[];
    for (int i = 0; i < floatingActionButtons.length; i++) {
      if (i > 0) floatingActionRow.add(const SizedBox(width: 10));
      floatingActionRow.add(floatingActionButtons[i]);
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: compact
          ? AppBar(
              actions: [
                Visibility(
                  visible: !chibimode,
                  child: IconButton(
                    onPressed: () => showSkinInfo(),
                    icon: const Icon(Icons.info_outline_rounded),
                  ),
                ),
                IconButton(
                  onPressed: () => chibify(),
                  icon: const Icon(Icons.sync_alt_outlined),
                ),
                Hero(
                  tag: 'button',
                  child: IconButton(
                    onPressed: () => fullscreen(),
                    icon: const Icon(Icons.fullscreen),
                  ),
                ),
              ],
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
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                // fichaGoBack evita dejar la pantalla en blanco en un deep link
                // sin ruta anterior.
                onPressed: () => fichaGoBack(context),
              ),
            )
          : null,
      body: ClipRect(
        child: Stack(
          children: [
            Stack(
              children: [
                Visibility(
                  visible: !chibimode,
                  maintainState: true,
                  child: PhotoViewGallery.builder(
                    scrollPhysics: const NeverScrollableScrollPhysics(),
                    scrollDirection: Axis.vertical,
                    childEnableAlwaysPan: true,
                    backgroundDecoration: BoxDecoration(
                      color:
                          Theme.of(context).colorScheme.surfaceContainerLowest,
                    ),
                    pageController: _pageController,
                    itemCount: widget.operator.skinsList.length,
                    builder: (BuildContext context, int index) {
                      return PhotoViewGalleryPageOptions(
                        filterQuality: FilterQuality.high,
                        imageProvider: _getImageProvider(index),
                        heroAttributes:
                            PhotoViewHeroAttributes(tag: '$selectedIndex hero'),
                      );
                    },
                  ),
                ),
                Visibility(
                  visible: chibimode,
                  maintainState: true,
                  child: const _ChibiView(),
                ),
              ],
            ),
            // Los botones van después de la galería: en un Stack los hijos
            // posteriores pintan encima y el arte (fondo opaco) los taparía.
            if (!compact)
              Positioned(
                top: topInset + 8,
                left: 8,
                child: _floatingArtButton(
                  translucentUi: translucentUi,
                  icon: Icons.arrow_back,
                  onTap: () => fichaGoBack(context),
                ),
              ),
            if (!compact)
              Positioned(
                top: topInset + 8,
                right: 8,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: floatingActionRow,
                ),
              ),
            if (compact)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Builder(
                  builder: (context) {
                    final double height = 80;
                    final carousel = Container(
                      margin: EdgeInsets.only(
                        bottom: MediaQuery.of(context).padding.bottom,
                      ),
                      height: height,
                      color: Theme.of(context)
                          .colorScheme
                          .surfaceDim
                          .withValues(alpha: translucentUi ? 0.5 : 1),
                      child: CarouselSlider(
                        carouselController: carouselController,
                        items: skinChildren,
                        options: CarouselOptions(
                          onPageChanged: (int index, _) => changeOpSkin(index),
                          enableInfiniteScroll: false,
                          viewportFraction: 0.3,
                        ),
                      ),
                    );

                    // Hace falta un ancho definido: ConstrainedBox solo deja
                    // constraints holgados al carrusel y la barra colapsa a
                    // ~160 px (viewportFraction de una fila sin límite).
                    final double screenWidth = MediaQuery.sizeOf(context).width;
                    final child = context.isCompact
                        ? carousel
                        : Center(
                            child: SizedBox(
                              width: screenWidth >= 720 ? 720 : screenWidth,
                              child: carousel,
                            ),
                          );

                    return translucentUi
                        ? TranslucentWidget(child: child)
                        : child;
                  },
                ),
              )
            else
              Positioned(
                right: 12,
                top: topInset + 64,
                bottom: bottomInset + (pillClash ? 84 + 12 : 16),
                child: SizedBox(width: 96, child: skinRail),
              ),
            hasDynamicArt && !chibimode
                ? Positioned(
                    left: compact ? null : 0,
                    right: compact ? 0 : null,
                    bottom: 0,
                    child: Container(
                      margin: EdgeInsets.only(
                        bottom: bottomInset + (compact ? 80 + 20 : 20),
                        left: compact ? 0.0 : 20,
                        right: compact ? 20 : 0.0,
                      ),
                      child: FloatingActionButton.small(
                        onPressed: () {
                          showDynamicSkin();
                        },
                        child: const Icon(Icons.play_arrow),
                      ),
                    ),
                  )
                : null,
          ].nullParser(),
        ),
      ),
    );
  }
}

class FullscreenArtsPage extends StatefulWidget {
  const FullscreenArtsPage(
    this.image, {
    super.key,
    required this.selectedIndex,
    required this.chibi,
  });

  final ImageProvider<Object> image;
  final int selectedIndex;
  final bool chibi;

  @override
  State<FullscreenArtsPage> createState() => _FullscreenArtsPageState();
}

class _FullscreenArtsPageState extends State<FullscreenArtsPage> {
  /// Controller propio: PhotoView solo dispone los controllers que crea él,
  /// así que este se lee/actualiza y se dispone aquí.
  final PhotoViewController _photoController = PhotoViewController();

  /// Tamaño natural de la imagen en píxeles, base de los límites de escala
  /// que calcula PhotoView (contained / covered).
  Size? _naturalSize;
  ImageStream? _imageStream;
  ImageStreamListener? _imageListener;

  @override
  void initState() {
    super.initState();
    // Oculta el chrome global (banners) y deja que la ruta reciba el alto
    // íntegro desde el primer frame.
    fullscreenRouteNotifier.value = true;
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeRight,
      DeviceOrientation.landscapeLeft,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    _imageStream = widget.image.resolve(const ImageConfiguration());
    _imageListener = ImageStreamListener((info, _) {
      // Solo lo lee el handler de rueda (sin rebuild): sin setState.
      _naturalSize = Size(
        info.image.width.toDouble(),
        info.image.height.toDouble(),
      );
    });
    _imageStream!.addListener(_imageListener!);
  }

  @override
  void dispose() {
    fullscreenRouteNotifier.value = false;
    if (_imageListener != null) {
      _imageStream?.removeListener(_imageListener!);
    }
    _photoController.dispose();
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    final double shortestSide =
        view.physicalSize.shortestSide / view.devicePixelRatio;
    SystemChrome.setPreferredOrientations(
      windowClassOf(shortestSide) == WindowClass.compact
          ? const <DeviceOrientation>[DeviceOrientation.portraitUp]
          : const <DeviceOrientation>[],
    );
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  /// Zoom con rueda (la rueda simple y Ctrl+rueda llegan ambos como
  /// `PointerScrollEvent` en web):
  ///   escala₂ = escala₁ · 1.0015^(-dy)   (dy < 0 al subir la rueda ⇒ zoom in)
  ///   anclaje al cursor: p₂ = p₁ + (1 - s₂/s₁)·(cursor - centro - p₁)
  ///                    ≡  p₂ = c - (s₂/s₁)·(c - p₁)   con c = cursor - centro
  /// El pinch y el doble tap siguen el camino normal de PhotoView; este handler
  /// solo escribe en el mismo `PhotoViewController`.
  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final double dy = event.scrollDelta.dy;
    final Size? natural = _naturalSize;
    final double? s1 = _photoController.value.scale;
    if (dy == 0 || natural == null || s1 == null || s1 <= 0) return;

    final Size viewport = MediaQuery.sizeOf(context);
    // Límites como los de PhotoView: initialScale (contained) por abajo y
    // covered·1.8 por arriba (su máximo documentado). Los defaults del
    // wrapper ([0, ∞]) no sirven como clamp.
    final double contained = math.min(
      viewport.width / natural.width,
      viewport.height / natural.height,
    );
    final double covered = math.max(
      viewport.width / natural.width,
      viewport.height / natural.height,
    );
    final double s2 = (s1 * math.pow(1.0015, -dy).toDouble())
        .clamp(contained, covered * 1.8)
        .toDouble();

    final Offset c =
        event.position - Offset(viewport.width / 2, viewport.height / 2);
    final Offset p1 = _photoController.value.position;
    final Offset p2 = c - (c - p1) * (s2 / s1);
    _photoController.updateMultiple(scale: s2, position: p2);
  }

  @override
  Widget build(BuildContext context) {
    void fullscreen() {
      Navigator.pop(context);
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        actions: [
          Hero(
            tag: 'button',
            child: IconButton(
              onPressed: () => fullscreen(),
              icon: const Icon(Icons.fullscreen_exit),
            ),
          ),
        ],
        backgroundColor: Colors.transparent,
        leading: const SizedBox(),
      ),
      body: widget.chibi
          ? const Center(
              child: Text('Chibi not supported yet'),
            )
          : Listener(
              // Captura la rueda (y Ctrl+rueda) sobre toda el área del arte
              // para hacer zoom hacia el cursor.
              behavior: HitTestBehavior.opaque,
              onPointerSignal: _handlePointerSignal,
              child: PhotoView(
                controller: _photoController,
                enablePanAlways: true,
                filterQuality: FilterQuality.high,
                imageProvider: widget.image,
                backgroundDecoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerLowest,
                ),
                heroAttributes: PhotoViewHeroAttributes(
                  tag: '${widget.selectedIndex} hero',
                ),
              ),
            ),
    );
  }
}

class _ChibiView extends StatelessWidget {
  const _ChibiView();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Text('Chibi not supported yet'),
    );
  }
}
