import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:sagahelper/components/shimmer.dart';
import 'package:sagahelper/components/shimmer_loading_mask.dart';

/// Esqueleto de un grid: cajas con shimmer con la forma del contenido que va a
/// aparecer. Es el estado "cargando de caché o parseando" (no hay red de por
/// medio), frente al saga, que es el estado "descargando".
class GridSkeleton extends StatelessWidget {
  const GridSkeleton({
    super.key,
    this.crossAxisCount = 4,
    this.childAspectRatio = 1.0,
    this.itemCount = 0,
    this.padding = const EdgeInsets.all(8.0),
    this.mainAxisSpacing = 4.0,
    this.crossAxisSpacing = 4.0,
  });

  final int crossAxisCount;
  final double childAspectRatio;

  /// Número de cajas; `0` ⇒ calcula las filas necesarias para llenar el alto.
  final int itemCount;
  final EdgeInsets padding;
  final double mainAxisSpacing;
  final double crossAxisSpacing;

  int _fillCount(BoxConstraints constraints) {
    if (!constraints.hasBoundedHeight || crossAxisCount <= 0) return 24;

    final double availableWidth = constraints.maxWidth -
        padding.horizontal -
        (crossAxisCount - 1) * crossAxisSpacing;
    final double availableHeight = constraints.maxHeight - padding.vertical;
    if (availableWidth <= 0 || availableHeight <= 0) return 24;

    final double tileWidth = availableWidth / crossAxisCount;
    final double rowHeight = tileWidth / childAspectRatio + mainAxisSpacing;
    final int rows = (availableHeight / rowHeight).ceil() + 1;
    return math.max(rows * crossAxisCount, crossAxisCount);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final int count = itemCount > 0 ? itemCount : _fillCount(constraints);
        return ShimmerSurface(
          child: GridView.builder(
            physics: const NeverScrollableScrollPhysics(),
            padding: padding,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              childAspectRatio: childAspectRatio,
              mainAxisSpacing: mainAxisSpacing,
              crossAxisSpacing: crossAxisSpacing,
            ),
            itemCount: count,
            itemBuilder: (BuildContext context, int index) =>
                const _SkeletonTile(),
          ),
        );
      },
    );
  }
}

/// Esqueleto de una lista: bloques con shimmer con la forma de las tarjetas.
class ListSkeleton extends StatelessWidget {
  const ListSkeleton({
    super.key,
    this.itemCount = 3,
    this.itemHeight = 160.0,
    this.padding = const EdgeInsets.all(12.0),
  });

  final int itemCount;
  final double itemHeight;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return ShimmerSurface(
      child: ListView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: padding,
        itemCount: itemCount,
        itemBuilder: (BuildContext context, int index) => Container(
          height: itemHeight,
          margin: const EdgeInsets.only(bottom: 12.0),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(16.0),
          ),
        ),
      ),
    );
  }
}

/// Envoltorio común: `Shimmer` + máscara + ignorar toques.
class ShimmerSurface extends StatelessWidget {
  const ShimmerSurface({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Shimmer(
      linearGradient: LinearGradient(
        colors: [
          colors.surfaceContainerLow,
          colors.surfaceContainerHighest,
          colors.surfaceContainerLow,
        ],
        stops: const [0.1, 0.3, 0.4],
        begin: const Alignment(-1.0, -0.3),
        end: const Alignment(1.0, 0.3),
        tileMode: TileMode.clamp,
      ),
      child: ShimmerLoadingMask(
        child: IgnorePointer(child: child),
      ),
    );
  }
}

class _SkeletonTile extends StatelessWidget {
  const _SkeletonTile();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16.0),
      ),
    );
  }
}
