import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/components/image_fetch_grid.dart';
import 'package:sagahelper/core/image_fetch_queue.dart';
import 'package:sagahelper/core/operator_grid.dart';
import 'package:sagahelper/core/responsive.dart';
import 'package:sagahelper/components/gamedata_status.dart';
import 'package:sagahelper/components/operator_route/op_route_filters_popup.dart';
import 'package:sagahelper/components/operator_route/op_route_search_not_found.dart';
import 'package:sagahelper/components/operator_info_page/operator_container.dart';
import 'package:sagahelper/components/saga_busy.dart';
import 'package:sagahelper/core/app_sheet.dart';
import 'package:sagahelper/models/config/types.dart';
import 'package:sagahelper/models/operator.dart';
import 'package:sagahelper/models/server_state.dart' show DataState;
import 'package:sagahelper/providers/cache_provider.dart';
import 'package:sagahelper/providers/config_provider.dart';
import 'package:sagahelper/providers/gamedata_recovery.dart';
import 'package:sagahelper/providers/image_fetch_registry.dart';
import 'package:sagahelper/providers/operator_list_provider.dart';
import 'package:sagahelper/providers/operator_search_provider.dart';
import 'package:sagahelper/providers/server_provider.dart';
import 'package:flutter/material.dart';
import 'package:sagahelper/components/traslucent_ui.dart';

class OperatorsPage extends ConsumerStatefulWidget {
  const OperatorsPage({super.key});

  @override
  ConsumerState<OperatorsPage> createState() => _OperatorsPageState();
}

class _OperatorsPageState extends ConsumerState<OperatorsPage> {
  late final TextEditingController _textController;
  late final MenuController _menuController;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController();
    _menuController = MenuController();
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void reloadgamedata() {
    ref.invalidate(cacheProvider);
    ref.invalidate(operatorListProvider);
    _menuController.close();
  }

  void showFilters() {
    showModalBottomSheet<void>(
      constraints: appSheetConstraints(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      enableDrag: true,
      clipBehavior: Clip.hardEdge,
      isScrollControlled: true,
      context: context,
      builder: (BuildContext context) {
        return const OpRouteFiltersPopup();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isSearching =
        ref.watch(operatorSearchProvider.select((p) => p.isSearching));
    final atLeastOneFilter = ref.watch(
        operatorSearchProvider.select((p) => p.operatorFilters.isNotEmpty),);
    final translucent =
        ref.watch(configProvider.select((p) => p.useTranslucentUi));
    final filteredOperatorList = ref.watch(filteredOperatorListProvider);
    final isFreshOperatorData =
        !filteredOperatorList.isLoading && filteredOperatorList.hasValue;
    final serverState = ref.watch(currentServerStateProvider);

    // Al terminar la descarga del gamedata hay que volver a pedir la lista.
    invalidateWhenGamedataSettles(ref);

    // Si la lista falla porque no hay gamedata, se pide la descarga una sola
    // vez por servidor (el check de arranque puede haber fallado).
    requestGamedataIfMissing(ref, filteredOperatorList.error);

    final bool downloading = serverState.state == DataState.downloading;

    final Widget content = switch (filteredOperatorList) {
      // Cargando operadores (descarga o parseo): solo el gif de saga.
      AsyncValue(isLoading: true) => downloading
          ? const GamedataStatusView(isDownloading: true)
          : const SagaBusy(),
      AsyncValue(hasError: true) => GamedataStatusView(
          isDownloading: downloading,
          onRetry: () =>
              ref.read(currentServerNotifierProvider).downloadLastest(),
        ),
      AsyncValue<List<Operator>>(:final value?) => value.isEmpty
          ? const OpRouteSearchNotFound()
          : OperatorListView(operators: value),
      _ => const SagaBusy(),
    };

    return Scaffold(
      extendBody: false,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: isSearching
            ? TextField(
                autofocus: true,
                textAlignVertical: TextAlignVertical.center,
                controller: _textController,
                decoration: InputDecoration(
                  prefixIcon: IconButton(
                    icon: const Icon(Icons.search_off),
                    onPressed: () {
                      _textController.text = '';
                      ref.read(operatorSearchProvider.notifier)
                        ..searchString = ''
                        ..isSearching = false;
                    },
                  ),
                  hintText: 'Search...',
                  border: const UnderlineInputBorder(),
                ),
                onChanged: (value) => ref
                    .read(operatorSearchProvider.notifier)
                    .searchString = value,
                onSubmitted: (value) => ref
                    .read(operatorSearchProvider.notifier)
                    .searchString = value,
              )
            : const Text('Operators'),
        flexibleSpace: ConditionalTranslucentWidget(
          conditional: translucent,
          child: Container(
            color: translucent ? Colors.transparent : null,
          ),
        ),
        backgroundColor: Theme.of(context)
            .colorScheme
            .surfaceContainer
            .withValues(alpha: translucent ? 0.5 : 1),
        actions: [
          if (!isSearching)
            IconButton(
              onPressed: () =>
                  ref.read(operatorSearchProvider.notifier).isSearching = true,
              icon: const Icon(Icons.search),
              tooltip: 'search operator',
            ),
          IconButton(
            onPressed: isFreshOperatorData ? showFilters : null,
            icon: Icon(
              Icons.filter_list,
              color: atLeastOneFilter ? Colors.amberAccent[400] : null,
            ),
            tooltip: 'Show filters',
          ),
          MenuAnchor(
            menuChildren: [
              ListTile(
                title: const Text('reload gamedata'),
                onTap: reloadgamedata,
                enabled: !filteredOperatorList.isLoading,
              ),
            ],
            controller: _menuController,
            builder: (
              BuildContext context,
              MenuController controller,
              Widget? child,
            ) {
              return IconButton(
                onPressed: () {
                  if (controller.isOpen) {
                    controller.close();
                  } else {
                    controller.open();
                  }
                },
                icon: const Icon(Icons.more_vert),
                tooltip: 'Show menu',
              );
            },
          ),
        ],
      ),
      // Host de scope de ruta: fija el token de las imágenes sin scope
      // explícito y, al desmontar, vacía su alcance. Va dentro del body para
      // que el token no se regenere con rebuilds del route.
      body: ImageFetchScopeHost(
        child: Padding(
          // En no-compact el gutter es 24 px; en compact se conservan 8.
          padding: EdgeInsets.symmetric(
            horizontal: context.isCompact ? 8.0 : context.contentGutter,
          ),
          // En no-compact el contenido se acota a `kWideContentCap`; el gutter
          // queda fuera del ConstrainedBox y en compact el hijo es `content`.
          child: context.isCompact
              ? content
              : Center(
                  child: ConstrainedBox(
                    constraints:
                        const BoxConstraints(maxWidth: kWideContentCap),
                    child: content,
                  ),
                ),
        ),
      ),
    );
  }
}

class OperatorListView extends ConsumerStatefulWidget {
  final List<Operator> operators;
  const OperatorListView({super.key, required this.operators});

  @override
  ConsumerState<OperatorListView> createState() => _OperatorListViewState();
}

/// Grid que prioriza la cola de descarga según la geometría real: cada tile
/// recibe un token estable y su prioridad inicial; en scroll/reshape se
/// recalcula el rango visible y se empuja al registry. Al volver a ser la ruta
/// actual (pop) se reprioriza.
class _OperatorListViewState extends ConsumerState<OperatorListView> {
  /// Índice → token estable por tile. Crear un `Object()` en `itemBuilder`
  /// regeneraría el scope en cada rebuild y `releaseScope` no coincidiría con
  /// el dispose real. Solo se reutiliza tras el dispose de su tile.
  final Map<int, Object> _tileTokens = <int, Object>{};

  final ScrollController _scrollController = ScrollController();

  /// Geometría real del grid (la fija el LayoutBuilder en cada build).
  int _crossAxisCount = 0;
  double _tileHeight = 0;
  double _paddingTop = 0;
  double _viewportHeight = 0;
  int _itemCount = 0;
  bool _geometryReady = false;

  /// Token del host que envuelve la vista; si no es la ruta actual, no reprioriza.
  Object? _routeScope;

  /// Evita apilar varios post-frame de re-aplicación en el mismo frame.
  bool _rangeApplyScheduled = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    ImageFetchRegistry.instance.addScopeListener(_onScopeChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _applyVisiblePriorities();
    });
  }

  @override
  void dispose() {
    ImageFetchRegistry.instance.removeScopeListener(_onScopeChanged);
    _scrollController.dispose();
    super.dispose();
  }

  /// El scroll corre antes del frame que construye los tiles que entran: se
  /// re-aplica en post-frame para que lo registrado durante ese build quede
  /// promovido antes del despacho. El hold del dispatch va emparejado con su
  /// release en el MISMO evento para no dejar retención huérfana.
  void _onScroll() {
    _applyVisiblePriorities();
    ImageFetchQueue.instance.holdDispatch();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ImageFetchQueue.instance.releaseDispatch();
    });
    if (_rangeApplyScheduled || !mounted) return;
    _rangeApplyScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _rangeApplyScheduled = false;
      if (mounted) _applyVisiblePriorities();
    });
  }

  /// La ruta que cubría esta desapareció (pop): recupera la prioridad visible
  /// de los tiles.
  void _onScopeChanged() => _applyVisiblePriorities();

  void _applyVisiblePriorities() {
    if (!mounted) return;
    final Object? routeScope = _routeScope;
    if (routeScope == null) return;
    // Mientras otra ruta esté encima no se promueve nada de lo nuestro.
    if (ImageFetchRegistry.instance.currentRoute != routeScope) {
      return;
    }
    final (int, int)? range = _visibleIndexRange();
    if (range == null) {
      return;
    }
    final (int first, int last) = range;
    ImageFetchRegistry.instance.applyRange(
      routeScope: routeScope,
      isVisible: (int index) => index >= first && index <= last,
    );
  }

  /// Rango de índices que intersecta el viewport con la geometría real. Las
  /// tiles de cacheExtent quedan fuera ⇒ `prefetch`; un tile vivo nunca se
  /// cancela, solo se reprioriza.
  (int, int)? _visibleIndexRange() {
    if (!_geometryReady ||
        _crossAxisCount <= 0 ||
        _tileHeight <= 0 ||
        _itemCount <= 0) {
      return null;
    }
    final double offset =
        _scrollController.hasClients ? _scrollController.offset : 0.0;
    // Fila que contiene al borde superior del viewport…
    final int firstRow = math.max(
      0,
      ((offset - _paddingTop) / _tileHeight).floor(),
    );
    // …y última fila cuyo borde superior queda por encima del inferior.
    final int lastRow =
        ((offset + _viewportHeight - _paddingTop) / _tileHeight).ceil() - 1;
    final int firstIndex = firstRow * _crossAxisCount;
    final int lastIndex = math.min(
      _itemCount - 1,
      (lastRow + 1) * _crossAxisCount - 1,
    );
    if (lastIndex < firstIndex) return null;
    return (firstIndex, lastIndex);
  }

  @override
  Widget build(BuildContext context) {
    // Token del host (inmutable mientras viva la ruta); el build corre después
    // del `initState` del host.
    _routeScope ??= ImageFetchScopeToken.of(context);
    // Sigue gobernando el badge y el cacheExtent de avatar/portrait; las
    // columnas ya no dependen de esta clave.
    final searchDelegate =
        ref.watch(configProvider.select((p) => p.operatorSearchDelegate));
    // Columnas por modo desde el mapa JSON (0 = Auto); rangos, fórmula y clamp
    // viven en `core/operator_grid.dart`.
    final columnsByMode =
        ref.watch(configProvider.select((p) => p.operatorGridColumnsByMode));
    final opDisplay =
        ref.watch(configProvider.select((p) => p.operatorDisplayMode));

    // El ancho se mide con LayoutBuilder DENTRO del padding (maxWidth ya
    // descuenta el gutter). La columna efectiva sale del helper único
    // `effectiveColumns` (Auto por modo o valor manual clampado).
    return LayoutBuilder(
      builder: (context, constraints) {
        final int crossAxisCount = effectiveColumns(
          mode: opDisplay,
          compact: context.isCompact,
          availableWidth: constraints.maxWidth,
          pref: columnsByMode[opDisplay] ?? 0,
        );

        // Splash 3:4, también en compact (excepción deliberada a la paridad).
        final double childAspectRatio = switch (opDisplay) {
          OperatorDisplayMode.portrait => 0.54,
          OperatorDisplayMode.avatar => 1.0,
          OperatorDisplayMode.splash => 3 / 4,
        };

        // Geometría real: 4 px de padding por lado (spacing 0) y alto según el
        // aspect ratio del modo.
        final double tileWidth = (constraints.maxWidth - 8) / crossAxisCount;
        _crossAxisCount = crossAxisCount;
        _tileHeight = tileWidth / childAspectRatio;
        _paddingTop = MediaQuery.paddingOf(context).top + 4.0;
        _viewportHeight = constraints.maxHeight;
        _itemCount = widget.operators.length;
        _geometryReady = tileWidth > 0 && constraints.hasBoundedHeight;

        // Reprioriza con la geometría nueva (reshape: columnas/modo/ventana).
        _applyVisiblePriorities();

        return RawScrollbar(
          thickness: 12,
          interactive: true,
          radius: const Radius.circular(12),
          minThumbLength: 48,
          mainAxisMargin: 4,
          thumbColor:
              Theme.of(context).colorScheme.secondary.withValues(alpha: 0.8),
          child: GridView.builder(
            itemCount: widget.operators.length,
            addAutomaticKeepAlives: true,
            controller: _scrollController,
            // Carga diferida de imágenes desactivada: `ScrollAwareImageProvider`
            // pospone el `resolve()` de cada `Image` al frame siguiente en
            // scroll rápido, y el release del dispatch ocurre antes ⇒ el
            // primer pump gastaría slots en cacheExtent. Con resolución
            // síncrona las entradas visibles existen antes del release.
            physics: const EagerImageLoadPhysics(),
            // En splash el arte E2 pesa 5-8 MB: prebufferizar ~3 filas; el
            // resto carga al hacer scroll. avatar/portrait conservan su fórmula.
            cacheExtent: switch (opDisplay) {
              OperatorDisplayMode.splash =>
                ((constraints.maxWidth - 8) / crossAxisCount) * 4 / 3 * 3,
              _ => (2000 * searchDelegate).toDouble(),
            },
            padding: EdgeInsets.fromLTRB(
              4.0,
              MediaQuery.paddingOf(context).top + 4.0,
              4.0,
              // En ventanas anchas se deja hueco para la pill flotante.
              MediaQuery.paddingOf(context).bottom +
                  (context.isCompact ? 4.0 : 96.0),
            ),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              childAspectRatio: childAspectRatio,
            ),
            itemBuilder: (context, index) {
              // Token estable por índice: el dispose del tile libera solo lo
              // suyo.
              final Object token = _tileTokens.putIfAbsent(index, Object.new);
              // La prioridad se lee en cada construcción de tile: en scroll no
              // hay rebuild del grid, así que un rango capturado en el último
              // layout quedaría obsoleto y los tiles que entran en pantalla
              // entrarían a la cola como `prefetch`.
              final bool covered =
                  ImageFetchRegistry.instance.currentRoute != _routeScope;
              final (int firstVisible, int lastVisible) =
                  _visibleIndexRange() ?? (0, -1);
              final bool inViewport =
                  !covered && index >= firstVisible && index <= lastVisible;
              return OperatorContainer(
                index: index,
                op: widget.operators[index],
                columns: crossAxisCount,
                scope: token,
                priority: inViewport
                    ? ImageFetchPriority.visible
                    : ImageFetchPriority.prefetch,
              );
            },
          ),
        );
      },
    );
  }
}
