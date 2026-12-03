import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:sagahelper/core/image_fetch_queue.dart';
import 'package:sagahelper/providers/image_fetch_registry.dart';

/// cacheExtent de las grids de cards (entidades/items): menos tiles
/// precacheados que el default para no encolar fades fuera del viewport.
const double kCardsGridCacheExtent = 160.0;

typedef ImageFetchGridItemBuilder = Widget Function(
  BuildContext context,
  int index,
  Object tileScope,
  ImageFetchPriority priority,
);

/// Grid con prioridad/cancelación de imágenes por scroll.
///
/// Reproduce el contrato de la lista de operadores: el host de ruta
/// (`ImageFetchScopeHost`) identifica la vista, cada índice recibe un token
/// estable y `ImageFetchRegistry.applyRange` promueve solo los tiles visibles
/// de esta ruta. Debe montarse dentro de `ImageFetchScopeHost`.
class ImageFetchGridView extends StatefulWidget {
  const ImageFetchGridView({
    super.key,
    required this.itemCount,
    required this.crossAxisCount,
    required this.itemBuilder,
    this.padding = EdgeInsets.zero,
    this.mainAxisSpacing = 0.0,
    this.crossAxisSpacing = 0.0,
    this.childAspectRatio = 1.0,
    this.cacheExtent = kCardsGridCacheExtent,
  });

  final int itemCount;
  final int crossAxisCount;
  final ImageFetchGridItemBuilder itemBuilder;
  final EdgeInsets padding;
  final double mainAxisSpacing;
  final double crossAxisSpacing;
  final double childAspectRatio;
  final double cacheExtent;

  @override
  State<ImageFetchGridView> createState() => _ImageFetchGridViewState();
}

class _ImageFetchGridViewState extends State<ImageFetchGridView> {
  final Map<int, Object> _tileTokens = <int, Object>{};
  final ScrollController _scrollController = ScrollController();

  int _crossAxisCount = 0;
  double _rowExtent = 0;
  double _paddingTop = 0;
  double _viewportHeight = 0;
  int _itemCount = 0;
  bool _geometryReady = false;
  Object? _routeScope;
  bool _rangeApplyScheduled = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    ImageFetchRegistry.instance.addScopeListener(_applyVisiblePriorities);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _applyVisiblePriorities();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _routeScope ??= ImageFetchScopeToken.of(context);
  }

  @override
  void dispose() {
    ImageFetchRegistry.instance.removeScopeListener(_applyVisiblePriorities);
    _scrollController.dispose();
    super.dispose();
  }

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

  void _applyVisiblePriorities() {
    if (!mounted) return;
    final Object? routeScope = _routeScope;
    if (routeScope == null) return;
    if (ImageFetchRegistry.instance.currentRoute != routeScope) return;
    final (int, int)? range = _visibleIndexRange();
    if (range == null) return;
    ImageFetchRegistry.instance.applyRange(
      routeScope: routeScope,
      isVisible: (int index) => index >= range.$1 && index <= range.$2,
    );
  }

  (int, int)? _visibleIndexRange() {
    if (!_geometryReady ||
        _crossAxisCount <= 0 ||
        _rowExtent <= 0 ||
        _itemCount <= 0) {
      return null;
    }
    final double offset =
        _scrollController.hasClients ? _scrollController.offset : 0.0;
    final int firstRow = math.max(
      0,
      ((offset - _paddingTop) / _rowExtent).floor(),
    );
    final int lastRow =
        ((offset + _viewportHeight - _paddingTop) / _rowExtent).ceil() - 1;
    final int firstIndex = firstRow * _crossAxisCount;
    final int lastIndex = math.min(
      _itemCount - 1,
      (lastRow + 1) * _crossAxisCount - 1,
    );
    if (lastIndex < firstIndex) return null;
    return (firstIndex, lastIndex);
  }

  bool _isInViewport(int index) {
    final Object? routeScope = _routeScope;
    if (routeScope == null ||
        ImageFetchRegistry.instance.currentRoute != routeScope) {
      return false;
    }
    final (int, int)? range = _visibleIndexRange();
    return range != null && index >= range.$1 && index <= range.$2;
  }

  @override
  Widget build(BuildContext context) {
    _routeScope ??= ImageFetchScopeToken.of(context);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final int columns = widget.crossAxisCount;
        if (columns <= 0) return const SizedBox.shrink();

        final double available =
            constraints.maxWidth - widget.padding.horizontal;
        final double tileWidth = (available -
                widget.crossAxisSpacing * (columns - 1)) /
            columns;
        _crossAxisCount = columns;
        _rowExtent =
            tileWidth / widget.childAspectRatio + widget.mainAxisSpacing;
        _paddingTop = widget.padding.top;
        _viewportHeight = constraints.maxHeight;
        _itemCount = widget.itemCount;
        _geometryReady = tileWidth > 0 && constraints.hasBoundedHeight;

        _applyVisiblePriorities();

        return GridView.builder(
          controller: _scrollController,
          physics: const EagerImageLoadPhysics(),
          cacheExtent: widget.cacheExtent,
          padding: widget.padding,
          itemCount: widget.itemCount,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            childAspectRatio: widget.childAspectRatio,
            mainAxisSpacing: widget.mainAxisSpacing,
            crossAxisSpacing: widget.crossAxisSpacing,
          ),
          itemBuilder: (BuildContext context, int index) {
            final Object token = _tileTokens.putIfAbsent(index, Object.new);
            final ImageFetchPriority priority = _isInViewport(index)
                ? ImageFetchPriority.visible
                : ImageFetchPriority.prefetch;
            return widget.itemBuilder(context, index, token, priority);
          },
        );
      },
    );
  }
}

/// Physics del grid que desactiva la carga diferida de imágenes.
///
/// `recommendDeferredLoading => false` hace síncrono el `resolve()` dentro del
/// build, de modo que `ImageFetchQueue` recibe las entradas visibles antes del
/// release del dispatch. El resto de la física se delega al padre, así que
/// límites, fling y overscroll no cambian.
class EagerImageLoadPhysics extends ScrollPhysics {
  const EagerImageLoadPhysics({super.parent});

  @override
  EagerImageLoadPhysics applyTo(ScrollPhysics? ancestor) =>
      EagerImageLoadPhysics(parent: buildParent(ancestor));

  @override
  bool recommendDeferredLoading(
    double velocity,
    ScrollMetrics metrics,
    BuildContext context,
  ) =>
      false;
}
