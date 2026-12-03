import 'package:flutter/material.dart';
import 'package:sagahelper/components/operator_info_page/operator_container.dart'
    show rarityColors;
import 'package:sagahelper/components/stored_image.dart';
import 'package:sagahelper/core/image_fetch_queue.dart';
import 'package:sagahelper/models/entities/catalog_entry.dart';
import 'package:sagahelper/providers/image_fetch_registry.dart';

/// Icono de reserva por tipo: se pinta bajo la imagen hasta su primer frame.
IconData entityFallbackIcon(CatalogKind kind) => switch (kind) {
      CatalogKind.enemy => Icons.pest_control,
      CatalogKind.token => Icons.auto_awesome,
      CatalogKind.trap => Icons.warning_amber_rounded,
      CatalogKind.unobtainableOperator => Icons.person_outline,
    };

/// Color del borde de la tile según el tipo y el nivel del enemigo.
Color entityBorderColor(CatalogEntry entry) => switch (entry.kind) {
      CatalogKind.enemy => switch (entry.enemyLevel) {
          'ELITE' => rarityColors[5],
          'BOSS' => rarityColors[6],
          _ => rarityColors[1],
        },
      CatalogKind.token || CatalogKind.trap => rarityColors[0],
      CatalogKind.unobtainableOperator =>
        rarityColors[entry.rarity.clamp(1, 6).toInt()],
    };

/// Etiqueta corta del tipo de la entidad.
String entityKindLabel(CatalogEntry entry) => switch (entry.kind) {
      CatalogKind.enemy => entry.enemyLevel ?? 'ENEMY',
      CatalogKind.token => 'TOKEN',
      CatalogKind.trap => 'TRAP',
      CatalogKind.unobtainableOperator => 'OPERATOR',
    };

/// Imagen de una entidad con su icono de reserva debajo.
///
/// El icono desaparece en cuanto la imagen decodifica su primer frame: los PNG
/// de tokens/traps tienen márgenes transparentes y, si no, se vería la silueta
/// por detrás. Si la imagen falla, el icono permanece como estado de error.
class EntityImageWithFallback extends StatefulWidget {
  const EntityImageWithFallback({
    super.key,
    required this.entry,
    required this.color,
    this.iconSize = 34.0,
    this.fit = BoxFit.contain,
    this.quality = FilterQuality.medium,
    this.fadeInDuration = const Duration(milliseconds: 700),
    this.fadeOutDuration = const Duration(milliseconds: 300),
    this.scope,
    this.priority = ImageFetchPriority.visible,
  });

  final CatalogEntry entry;
  final Color color;
  final double iconSize;
  final BoxFit fit;
  final FilterQuality quality;
  final Duration fadeInDuration;
  final Duration fadeOutDuration;
  final Object? scope;
  final ImageFetchPriority priority;

  @override
  State<EntityImageWithFallback> createState() =>
      _EntityImageWithFallbackState();
}

class _EntityImageWithFallbackState extends State<EntityImageWithFallback> {
  final ValueNotifier<bool> _loaded = ValueNotifier<bool>(false);

  @override
  void didUpdateWidget(covariant EntityImageWithFallback oldWidget) {
    super.didUpdateWidget(oldWidget);
    // El grid reutiliza el elemento al cambiar el orden: no heredar el estado
    // de la entidad anterior.
    if (oldWidget.entry.id != widget.entry.id) _loaded.value = false;
  }

  @override
  void dispose() {
    _loaded.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ValueListenableBuilder<bool>(
          valueListenable: _loaded,
          builder: (BuildContext context, bool loaded, Widget? child) {
            return IgnorePointer(
              child: AnimatedOpacity(
                opacity: loaded ? 0.0 : 1.0,
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeOutCubic,
                child: AnimatedScale(
                  scale: loaded ? 0.86 : 1.0,
                  duration: const Duration(milliseconds: 500),
                  curve: Curves.easeOutCubic,
                  child: child,
                ),
              ),
            );
          },
          child: Center(
            child: Icon(
              entityFallbackIcon(widget.entry.kind),
              size: widget.iconSize,
              color: widget.color,
            ),
          ),
        ),
        StoredCustomImage(
          key: ValueKey(widget.entry.id),
          filename: widget.entry.imageFilename,
          type: widget.entry.imageType,
          imageUrl: widget.entry.imageUrl,
          fit: widget.fit,
          quality: widget.quality,
          fadeInDuration: widget.fadeInDuration,
          fadeOutDuration: widget.fadeOutDuration,
          scope: widget.scope,
          priority: widget.priority,
          placeholder: const AssetImage('assets/placeholders/avatar.png'),
          placeholderColor: Colors.transparent,
          placeholderColorBlendMode: BlendMode.modulate,
          placeholderOnError: false,
          onImageLoaded: () {
            if (!_loaded.value) _loaded.value = true;
          },
        ),
      ],
    );
  }
}

/// Tile de una entidad: cuadrada como el sprite (158×158), imagen a sangre,
/// nombre sobre un scrim y chip de tipo.
class EntityTile extends StatefulWidget {
  const EntityTile({
    super.key,
    required this.index,
    required this.entry,
    this.scope,
    this.priority = ImageFetchPriority.visible,
    this.onTap,
  });

  final int index;
  final CatalogEntry entry;
  final Object? scope;
  final ImageFetchPriority priority;
  final VoidCallback? onTap;

  @override
  State<EntityTile> createState() => _EntityTileState();
}

class _EntityTileState extends State<EntityTile> {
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
    if (token != null) {
      final Object? routeScope = ImageFetchScopeToken.of(context);
      if (routeScope != null) {
        ImageFetchRegistry.instance.registerTile(
          token,
          index: widget.index,
          urls: <String>[widget.entry.imageUrl],
          routeScope: routeScope,
        );
      }
    }
    return _EntityTileBody(
      entry: widget.entry,
      scope: widget.scope,
      priority: widget.priority,
      onTap: widget.onTap,
    );
  }
}

class _EntityTileBody extends StatelessWidget {
  const _EntityTileBody({
    required this.entry,
    required this.scope,
    required this.priority,
    this.onTap,
  });

  final CatalogEntry entry;
  final Object? scope;
  final ImageFetchPriority priority;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Color color = entityBorderColor(entry);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(color: color.withValues(alpha: 0.55)),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.22),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16.0),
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
                    color.withValues(alpha: 0.30),
                    color.withValues(alpha: 0.06),
                  ],
                ),
              ),
            ),
            EntityImageWithFallback(
              entry: entry,
              color: color,
              quality: FilterQuality.low,
              fadeInDuration: const Duration(milliseconds: 150),
              fadeOutDuration: const Duration(milliseconds: 150),
              scope: scope,
              priority: priority,
            ),
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 46,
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
              left: 8.0,
              right: 8.0,
              bottom: 6.0,
              child: Text(
                entry.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  shadows: [Shadow(blurRadius: 2)],
                ),
              ),
            ),
            Positioned(
              top: 8.0,
              left: 8.0,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.0),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: color.withValues(alpha: 0.7)),
                ),
                child: Text(
                  entityKindLabel(entry),
                  style: TextStyle(
                    color: color,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                  ),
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
