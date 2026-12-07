import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gradient_borders/box_borders/gradient_box_border.dart';
import 'package:sagahelper/components/operator_info_page/new_operator_badge.dart';
import 'package:sagahelper/components/stored_image.dart';
import 'package:sagahelper/core/asset_service.dart';
import 'package:sagahelper/core/global_data.dart';
import 'package:sagahelper/core/image_fetch_queue.dart';
import 'package:sagahelper/core/responsive.dart';
import 'package:sagahelper/models/config/local_data_manager.dart';
import 'package:sagahelper/models/config/types.dart' show OperatorDisplayMode;
import 'package:sagahelper/models/filters.dart';
import 'package:sagahelper/models/operator.dart';
import 'package:sagahelper/providers/config_provider.dart';
import 'package:flutter/material.dart';
import 'package:sagahelper/providers/favorites_provider.dart';
import 'package:sagahelper/providers/image_fetch_registry.dart';
import 'package:sagahelper/providers/operator_news_provider.dart';
import 'package:sagahelper/providers/operator_search_provider.dart';
import 'package:sagahelper/providers/style_provider.dart';
import 'package:sagahelper/utils/extensions.dart';

const List<Color> rarityColors = [
  Color.fromARGB(255, 69, 69, 69), // entities
  Color(0xFF9c9c9c),
  Color(0xFFd8dd5a),
  Color(0xFF4aabea),
  Color(0xFFcfc2d1),
  Color(0xFFf1c644),
  Color.fromARGB(255, 255, 93, 12),
];

class OperatorContainer extends ConsumerStatefulWidget {
  final Operator op;
  final int index;

  /// Cross-axis count efectivo del grid (0 = sin información ⇒ el nombre se
  /// decide solo por el ancho de la tile).
  final int columns;

  /// Token propio del tile (estable por elemento): sus imágenes lo usan como
  /// scope y el dispose del tile libera solo lo pendiente de ESTE tile.
  final Object? scope;

  /// Prioridad inicial en la cola (visible en viewport, prefetch en
  /// cacheExtent); el scroll la corrige.
  final ImageFetchPriority priority;

  /// Prefijo de la ruta de detalle cuando no se pasa [detailRouteBuilder].
  final String detailRoutePrefix;

  final String Function(String operatorId)? detailRouteBuilder;

  /// Insignia opcional de estado de cuenta (owned/level).
  final Widget? accountBadge;

  /// Tag del Hero; el roster de cuenta usa un namespace distinto.
  final Object? heroTag;

  const OperatorContainer({
    super.key,
    required this.index,
    required this.op,
    this.columns = 0,
    this.scope,
    this.priority = ImageFetchPriority.visible,
    this.detailRoutePrefix = '/operators',
    this.detailRouteBuilder,
    this.accountBadge,
    this.heroTag,
  });

  @override
  ConsumerState<OperatorContainer> createState() => _OperatorContainerState();
}

class _OperatorContainerState extends ConsumerState<OperatorContainer> {
  @override
  void dispose() {
    final Object? token = widget.scope;
    if (token != null) {
      ImageFetchRegistry.instance.unregisterTile(token);
      // Posponer la cancelación al final del frame permite que los `resolve()`
      // del mismo frame (p. ej. la cabecera con la URL compartida) registren
      // su interés antes de vaciar el scope.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ImageFetchQueue.instance.releaseScope(token);
      });
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Operator op = widget.op;
    final int columns = widget.columns;
    final Object? tileScope = widget.scope;
    final Object? routeScope = ImageFetchScopeToken.of(context);

    final String ghAvatarLink = operatorAvatarUrl(op.id);
    final String ghPotraitLink =
        '$kPortraitRepo/${op.id}${opIdMustHaveE2Portrait.contains(op.id) ? '_2' : '_1'}.png';

    final opDisplay =
        ref.watch(configProvider.select((p) => p.operatorDisplayMode));
    final searchDelegate =
        ref.watch(configProvider.select((p) => p.operatorSearchDelegate));
    final showFavoriteBadge =
        ref.watch(configProvider.select((p) => p.showFavoriteBadge));
    final favorites = ref.watch(favoritesProvider);
    final isFavorite = favorites.contains(op.id);
    final showNewBadge =
        ref.watch(configProvider.select((p) => p.showNewOperatorBadge));
    final newOperatorIds = ref.watch(newOperatorIdsProvider);
    final bool isNewOperator = showNewBadge && newOperatorIds.contains(op.id);

    String imgLink = switch (opDisplay) {
      OperatorDisplayMode.avatar => ghAvatarLink,
      OperatorDisplayMode.portrait => ghPotraitLink,
      // En splash este enlace no se usa: el fallback ≤3★ pinta la skin por
      // defecto. El case se mantiene por exhaustividad.
      OperatorDisplayMode.splash => ghPotraitLink,
    };

    // Arte Elite 2: `displaySkin.skinGroupId == 'ILLUST_2'` → skinGroupId
    // raíz → respaldo por id (`illust_{id}_2`). Sin E2 (≤3★) ⇒ null y se usa
    // el arte de la skin por defecto.
    final bool isSplash = opDisplay == OperatorDisplayMode.splash;
    String? e2IllustId;
    String? illustPatternId;
    if (isSplash) {
      for (final skin in op.skinsList) {
        final Object? illust = skin['illustId'];
        if (illust is! String) continue;
        final Object? display = skin['displaySkin'];
        final Object? displayGroup =
            display is Map ? display['skinGroupId'] : null;
        if (displayGroup == 'ILLUST_2' || skin['skinGroupId'] == 'ILLUST_2') {
          e2IllustId = illust;
          break;
        }
        if (illust == 'illust_${op.id}_2') illustPatternId = illust;
      }
    }
    // Mismo filename/URL que `art_page.dart` ⇒ la card comparte caché (HTTP y
    // disco) con la pestaña Art.
    final String? e2ArtId =
        (e2IllustId ?? illustPatternId)?.replaceFirst('illust_', '');

    void openOperatorInfo(Operator currOp) async {
      final String route =
          widget.detailRouteBuilder?.call(currOp.id) ??
              '${widget.detailRoutePrefix}/${currOp.id}';
      FilterTag? filter = await context.push<FilterTag>(route);
      if (filter != null) {
        ref.read(operatorSearchProvider.notifier)
          ..clearOperatorFilters()
          ..addOperatorFilter(filter);
      }
    }

    void showContextMenu(LongPressStartDetails details) {
      final RenderBox? overlay =
          Overlay.of(context).context.findRenderObject() as RenderBox?;

      showMenu<String>(
        context: context,
        position: RelativeRect.fromLTRB(
          details.globalPosition.dx,
          details.globalPosition.dy,
          overlay!.size.width - details.globalPosition.dx,
          overlay.size.height - details.globalPosition.dy,
        ),
        items: [
          PopupMenuItem<String>(
            value: 'favorite',
            child: Row(
              children: [
                Icon(
                  isFavorite ? Icons.favorite : Icons.favorite_border,
                  color: isFavorite ? Colors.red : null,
                ),
                const SizedBox(width: 8),
                Text(isFavorite ? 'Remove from favorites' : 'Add to favorites'),
              ],
            ),
          ),
        ],
      ).then((value) {
        if (value == 'favorite') {
          ref.read(favoritesProvider.notifier).toggleFavorite(op.id);
        }
      });
    }

    final badgeIconSize = switch (searchDelegate) {
      2 => 16.0,
      3 => 18.0,
      4 => 18.0,
      5 => 16.0,
      _ => 16.0,
    };

    // Splash: arte E2 o, en ≤3★, arte de la skin por defecto, con contain +
    // center y sin zoom (arte entero en el tile 3:4; huecos laterales
    // aceptados).
    final Widget imageChild;
    String mainImageUrl;
    if (!isSplash) {
      mainImageUrl = imgLink;
      final String cacheFilename = opDisplay == OperatorDisplayMode.avatar
          ? operatorAvatarCacheFilename(op.id)
          : '${op.id}_dl${OperatorDisplayMode.portrait.index.toString()}.png';
      imageChild = StoredCustomImage(
        key: ValueKey(cacheFilename),
        filename: cacheFilename,
        type: CacheType.operatorAvatar,
        imageUrl: mainImageUrl,
        fit: BoxFit.fitWidth,
        // El tile nunca se ve a tamaño completo; Art sí usa alta calidad.
        quality: FilterQuality.low,
        scope: tileScope,
        priority: widget.priority,
        // Placeholder para offline/404; online se modula a transparente.
        placeholder: const AssetImage('assets/placeholders/avatar.png'),
        placeholderColor: Colors.transparent,
        placeholderColorBlendMode: BlendMode.modulate,
        placeholderOnError: false,
      );
    } else if (e2ArtId != null) {
      mainImageUrl = '$kArtRepo/$e2ArtId.png'.githubEncode();
      imageChild = StoredCustomImage(
        key: ValueKey('${op.id}_$e2ArtId.png'),
        filename: '${op.id}_$e2ArtId.png',
        type: CacheType.operatorArt,
        imageUrl: mainImageUrl,
        quality: FilterQuality.low,
        scope: tileScope,
        priority: widget.priority,
        fit: BoxFit.contain,
        alignment: Alignment.center,
        placeholder: const AssetImage('assets/placeholders/avatar.png'),
        placeholderColor: Colors.transparent,
        placeholderColorBlendMode: BlendMode.modulate,
        placeholderOnError: false,
      );
    } else {
      // Skin por defecto: índice 0 de skinsList (igual que `art_page.dart` ⇒
      // comparte caché con la pestaña Art); respaldo `{id}_1`.
      final Object? firstIllust =
          op.skinsList.isNotEmpty ? op.skinsList[0]['illustId'] : null;
      final String defaultArtId =
          (firstIllust is String ? firstIllust : 'illust_${op.id}_1')
              .replaceFirst('illust_', '');
      mainImageUrl = '$kArtRepo/$defaultArtId.png'.githubEncode();
      imageChild = StoredCustomImage(
        key: ValueKey('${op.id}_$defaultArtId.png'),
        filename: '${op.id}_$defaultArtId.png',
        type: CacheType.operatorArt,
        imageUrl: mainImageUrl,
        quality: FilterQuality.low,
        scope: tileScope,
        priority: widget.priority,
        fit: BoxFit.contain,
        alignment: Alignment.center,
        placeholder: const AssetImage('assets/placeholders/avatar.png'),
        placeholderColor: Colors.transparent,
        placeholderColorBlendMode: BlendMode.modulate,
        placeholderOnError: false,
      );
    }

    final tileImage = Hero(
      tag: widget.heroTag ?? op.id,
      child: imageChild,
    );

    final styleColors = ref.watch(styleProvider).colors;
    final String classIcon =
        'assets/classes/class_${op.profession.toLowerCase()}.png';
    final String subIcon =
        'assets/subclasses/sub_${op.subProfessionId.toLowerCase()}_icon.png';
    // URL de red compartida entre tiles: se registra para repriorizarla por
    // scroll y se libera con el scope del tile.
    final String subIconUrl =
        '$kSubProfessionIconRepo/sub_${op.subProfessionId.toLowerCase()}_icon.png'
            .githubEncode();

    // Barra inferior splash: scrim + fila de datos; se degrada a solo nombre
    // en tiles estrechas o compact y se oculta con `searchDelegate > 4`. El
    // chip de posición usa ancho fijo para no desbordar con texto grande.
    final Widget splashBottomBar = Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Visibility(
        visible: searchDelegate <= 4,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Color.fromARGB(0, 0, 0, 0),
                Color.fromARGB(165, 0, 0, 0),
              ],
              stops: [0, 1],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final bool fullInfo =
                  !context.isCompact && constraints.maxWidth >= 200;
              const TextStyle nameStyle = TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                shadows: [Shadow(blurRadius: 1.5)],
              );

              final Widget info = fullInfo
                  ? Row(
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (int i = 0; i < op.rarity; i++)
                              Icon(
                                Icons.star_rounded,
                                size: 13,
                                color: rarityColors[op.rarity],
                              ),
                          ],
                        ),
                        const SizedBox(width: 6),
                        Image.asset(classIcon, width: 16, height: 16),
                        const SizedBox(width: 4),
                        AssetService.assetSet.contains(subIcon)
                            ? Image.asset(subIcon, width: 16, height: 16)
                            : StoredFadeInImage(
                                filename:
                                    'sub_${op.subProfessionId.toLowerCase()}_icon.png',
                                imageUrl: subIconUrl,
                                width: 16,
                                height: 16,
                                scope: tileScope,
                                priority: widget.priority,
                              ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: op.position == 'RANGED'
                                  ? styleColors.yellow
                                  : styleColors.red,
                            ),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            op.position.toLowerCase().capitalize(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            // Ancho fijo: no escala con el sistema para no
                            // desbordar la fila.
                            textScaler: TextScaler.noScaling,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            op.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: nameStyle,
                          ),
                        ),
                      ],
                    )
                  : Text(
                      op.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: nameStyle,
                    );

              return Padding(
                padding: EdgeInsets.fromLTRB(
                  6,
                  fullInfo ? 8 : 6,
                  6,
                  fullInfo ? 4 : 3,
                ),
                child: info,
              );
            },
          ),
        ),
      ),
    );

    // Registro token ↔ índice ↔ URLs: el grid reprioriza por scroll/reshape y
    // la ruta vacía el scope al salir. Idempotente por rebuild.
    if (tileScope != null && routeScope != null) {
      ImageFetchRegistry.instance.registerTile(
        tileScope,
        index: widget.index,
        urls: [mainImageUrl, subIconUrl],
        routeScope: routeScope,
      );
    }

    return Container(
      margin: const EdgeInsets.all(4.0),
      decoration: BoxDecoration(
        border: op.rarity == 6
            ? const GradientBoxBorder(
                gradient: LinearGradient(
                  colors: [
                    Color.fromARGB(255, 255, 93, 12),
                    Color.fromARGB(255, 248, 215, 29),
                    Color(0xffc5f503),
                  ],
                  stops: [0, 0.45, 1],
                  begin: Alignment.topLeft,
                  end: Alignment(1.0, 1.0),
                ),
                width: 1.0,
              )
            : Border.all(color: rarityColors[op.rarity]),
        borderRadius: BorderRadius.circular(10.0),
        gradient: LinearGradient(
          colors: [
            rarityColors[op.rarity].withAlpha(125),
            Colors.transparent,
          ],
          stops: const [0, 1],
          begin: const Alignment(-1.1, -0.7),
          end: const Alignment(1.0, 1.0),
        ),
        boxShadow: [
          const BoxShadow(
            blurRadius: 3.0,
            blurStyle: BlurStyle.outer,
            color: Colors.black45,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9.0),
        clipBehavior: Clip.hardEdge,
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: [
            // El tile nace con constraints tight y crece con la ventana: con
            // constraints loose RenderImage no escala y deja el contenedor
            // vacío en ventanas anchas. En compact la caja es menor que el
            // intrinsic, así que el resultado no cambia.
            // Splash siempre llena la tile; en compact se conserva el layout
            // original de los demás modos.
            if (isSplash)
              Positioned.fill(child: tileImage)
            else if (context.isCompact)
              tileImage
            else
              Positioned.fill(child: tileImage),
            Positioned.fill(
              child: Visibility(
                visible: !isSplash,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    // Nombre visible si hay ≤4 columnas o la tile mide al
                    // menos 100 px; splash gobierna su propia barra.
                    final bool showName = (columns > 0 && columns <= 4) ||
                        constraints.maxWidth >= 100;
                    return Visibility(
                      visible: showName,
                      child: DecoratedBox(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Color.fromARGB(0, 0, 0, 0),
                              Color.fromARGB(140, 0, 0, 0),
                            ],
                            stops: [0.6, 1],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                        ),
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Padding(
                            padding: const EdgeInsets.only(
                              bottom: 1.5,
                              left: 4,
                              right: 4,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  op.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    shadows: [Shadow(blurRadius: 1.5)],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            if (isSplash) splashBottomBar,
            if (isNewOperator)
              const Positioned(
                top: 4,
                left: 4,
                child: NewOperatorBadge(),
              ),
            if (widget.accountBadge != null)
              Positioned(
                top: isNewOperator ? 30 : 4,
                left: 4,
                child: widget.accountBadge!,
              ),
            if (showFavoriteBadge && isFavorite)
              Positioned(
                top: 4,
                right: 4,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.red.withValues(alpha: 0.5),
                        blurRadius: 4,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(4.0),
                    child: Icon(
                      Icons.favorite_rounded,
                      color: const Color(0xFFFF1744),
                      size: badgeIconSize,
                    ),
                  ),
                ),
              ),
            Positioned.fill(
              child: GestureDetector(
                onLongPressStart: showContextMenu,
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    splashColor: rarityColors[op.rarity].withAlpha(45),
                    highlightColor: rarityColors[op.rarity].withAlpha(35),
                    onTap: () => openOperatorInfo(op),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
