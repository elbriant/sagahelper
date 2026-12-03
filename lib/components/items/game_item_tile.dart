import 'package:flutter/material.dart';
import 'package:sagahelper/components/operator_info_page/operator_container.dart'
    show rarityColors;
import 'package:sagahelper/components/stored_image.dart';
import 'package:sagahelper/core/global_data.dart';
import 'package:sagahelper/core/image_fetch_queue.dart';
import 'package:sagahelper/models/config/local_data_manager.dart';
import 'package:sagahelper/models/items/game_item.dart';
import 'package:sagahelper/providers/image_fetch_registry.dart';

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
  });

  final int index;
  final GameItem item;
  final Object? scope;
  final ImageFetchPriority priority;
  final VoidCallback? onTap;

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
    );
  }
}

class _GameItemTileBody extends StatelessWidget {
  const _GameItemTileBody({
    required this.item,
    required this.scope,
    required this.priority,
    this.onTap,
  });

  final GameItem item;
  final Object? scope;
  final ImageFetchPriority priority;
  final VoidCallback? onTap;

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
            if (iconId != null)
              Padding(
                padding: const EdgeInsets.all(6.0),
                child: StoredCustomImage(
                  key: ValueKey(iconId),
                  filename: '$iconId.png',
                  type: CacheType.itemIcon,
                  imageUrl: itemIconUrl(iconId),
                  fit: BoxFit.contain,
                  quality: FilterQuality.low,
                  fadeInDuration: const Duration(milliseconds: 150),
                  fadeOutDuration: const Duration(milliseconds: 150),
                  scope: scope,
                  priority: priority,
                  placeholder:
                      const AssetImage('assets/placeholders/avatar.png'),
                  placeholderColor: Colors.transparent,
                  placeholderColorBlendMode: BlendMode.modulate,
                  placeholderOnError: false,
                ),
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
