import 'package:flutter/material.dart';
import 'package:sagahelper/components/operator_info_page/operator_container.dart'
    show rarityColors;
import 'package:sagahelper/components/stored_image.dart';
import 'package:sagahelper/core/global_data.dart';
import 'package:sagahelper/core/image_fetch_queue.dart';
import 'package:sagahelper/models/config/local_data_manager.dart';
import 'package:sagahelper/models/items/game_item.dart';
import 'package:sagahelper/providers/image_fetch_registry.dart';
import 'package:transparent_image/transparent_image.dart';

/// Icono de reserva por categoría: no todos los items tienen imagen.
IconData itemFallbackIcon(ItemCategory? category) => switch (category) {
      ItemCategory.material => Icons.inventory_2_outlined,
      ItemCategory.consume => Icons.bolt,
      ItemCategory.normal => Icons.category_outlined,
      _ => Icons.confirmation_number_outlined,
    };

/// Tile de item: cuadrada como el icono (184×184), imagen a sangre, nombre
/// sobre un scrim y borde por rareza.
class GameItemTile extends StatefulWidget {
  const GameItemTile({
    super.key,
    required this.index,
    required this.item,
    this.scope,
    this.priority = ImageFetchPriority.visible,
    this.onTap,
    this.count,
  });

  final int index;
  final GameItem item;
  final Object? scope;
  final ImageFetchPriority priority;
  final VoidCallback? onTap;
  final int? count;

  @override
  State<GameItemTile> createState() => _GameItemTileState();
}

class _GameItemTileState extends State<GameItemTile> {
  @override
  void dispose() {
    final Object? token = widget.scope;
    if (token != null) {
      ImageFetchRegistry.instance.unregisterTile(token);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ImageFetchQueue.instance.releaseScope(token);
      });
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Object? token = widget.scope;
    final String? iconId = widget.item.iconId;
    if (token != null && iconId != null) {
      final Object? routeScope = ImageFetchScopeToken.of(context);
      if (routeScope != null) {
        ImageFetchRegistry.instance.registerTile(
          token,
          index: widget.index,
          urls: <String>[itemIconUrl(iconId)],
          routeScope: routeScope,
        );
      }
    }
    return _GameItemTileBody(
      item: widget.item,
      scope: widget.scope,
      priority: widget.priority,
      onTap: widget.onTap,
      count: widget.count,
    );
  }
}

class _ItemIcon extends StatefulWidget {
  const _ItemIcon({
    required this.iconId,
    required this.color,
    required this.category,
    required this.scope,
    required this.priority,
  });

  final String? iconId;
  final Color color;
  final ItemCategory? category;
  final Object? scope;
  final ImageFetchPriority priority;

  @override
  State<_ItemIcon> createState() => _ItemIconState();
}

class _ItemIconState extends State<_ItemIcon> {
  bool _loaded = false;

  @override
  void didUpdateWidget(covariant _ItemIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.iconId != widget.iconId) _loaded = false;
  }

  @override
  Widget build(BuildContext context) {
    final String? iconId = widget.iconId;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (iconId == null || !_loaded)
          Center(
            child: Icon(
              itemFallbackIcon(widget.category),
              size: 36.0,
              color: widget.color.withValues(alpha: 0.55),
            ),
          ),
        if (iconId != null)
          Padding(
            padding: const EdgeInsets.all(6.0),
            child: StoredCustomImage(
              key: ValueKey<String>(iconId),
              filename: '$iconId.png',
              type: CacheType.itemIcon,
              imageUrl: itemIconUrl(iconId),
              fit: BoxFit.contain,
              quality: FilterQuality.low,
              fadeInDuration: const Duration(milliseconds: 150),
              fadeOutDuration: const Duration(milliseconds: 150),
              scope: widget.scope,
              priority: widget.priority,
              placeholder: MemoryImage(kTransparentImage),
              placeholderOnError: false,
              onImageLoaded: () {
                if (mounted && !_loaded) setState(() => _loaded = true);
              },
            ),
          ),
      ],
    );
  }
}

class _GameItemTileBody extends StatelessWidget {
  const _GameItemTileBody({
    required this.item,
    required this.scope,
    required this.priority,
    this.onTap,
    this.count,
  });

  final GameItem item;
  final Object? scope;
  final ImageFetchPriority priority;
  final VoidCallback? onTap;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final Color color = rarityColors[item.rarity];
    final String? iconId = item.iconId;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14.0),
        border: Border.all(color: color.withValues(alpha: 0.55)),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.20),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14.0),
        clipBehavior: Clip.hardEdge,
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    color.withValues(alpha: 0.28),
                    color.withValues(alpha: 0.05),
                  ],
                ),
              ),
            ),
            _ItemIcon(
              iconId: iconId,
              color: color,
              category: item.category,
              scope: scope,
              priority: priority,
            ),
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 42,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00000000), Color(0xCC000000)],
                  ),
                ),
              ),
            ),
            if (count != null)
              Positioned(
                top: 5.0,
                right: 5.0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(6.0),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5.0,
                      vertical: 2.0,
                    ),
                    child: Text(
                      '$count',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.0,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              left: 6.0,
              right: 6.0,
              bottom: 5.0,
              child: Text(
                item.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  shadows: [Shadow(blurRadius: 2)],
                ),
              ),
            ),
            Positioned.fill(
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: onTap,
                  splashColor: color.withValues(alpha: 0.18),
                  highlightColor: color.withValues(alpha: 0.10),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
