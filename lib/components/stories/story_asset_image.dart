import 'package:flutter/foundation.dart' show kIsWeb, listEquals;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/core/cached_image_provider.dart';
import 'package:sagahelper/models/config/local_data_manager.dart';
import 'package:sagahelper/providers/connectivity_provider.dart';
import 'package:transparent_image/transparent_image.dart';

/// Prueba URLs en orden y usa [fallback] cuando ninguna carga; offline solo
/// prueba candidatos cacheados en IO. El lector nunca enseña un icono roto.
class StoryAssetImage extends ConsumerStatefulWidget {
  const StoryAssetImage({
    super.key,
    required this.urls,
    required this.cacheName,
    this.fit = BoxFit.contain,
    this.width,
    this.height,
    this.cacheWidth,
    this.cacheHeight,
    this.alignment = Alignment.center,
    this.fallback,
    this.fadeIn = false,
  });

  final List<String> urls;
  final String cacheName;
  final BoxFit fit;
  final double? width;
  final double? height;
  final int? cacheWidth;
  final int? cacheHeight;
  final Alignment alignment;
  final Widget? fallback;
  final bool fadeIn;

  @override
  ConsumerState<StoryAssetImage> createState() => _StoryAssetImageState();
}

class _StoryAssetImageState extends ConsumerState<StoryAssetImage> {
  int _index = 0;

  @override
  void didUpdateWidget(covariant StoryAssetImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.urls, widget.urls)) _index = 0;
  }

  @override
  Widget build(BuildContext context) {
    final bool connected = ref.watch(effectiveIsConnectedProvider);
    int index = _index;
    if (!connected) {
      if (kIsWeb) return widget.fallback ?? const SizedBox.shrink();
      index = -1;
      for (int i = _index; i < widget.urls.length; i++) {
        final file = LocalDataManager.localCacheFile(
          _cacheFilename(widget.urls[i]),
          CacheType.storyImage,
        );
        if (file.existsSync() && file.lengthSync() > 0) {
          index = i;
          break;
        }
      }
      if (index < 0) return widget.fallback ?? const SizedBox.shrink();
    }
    if (index >= widget.urls.length) {
      return widget.fallback ?? const SizedBox.shrink();
    }
    final String url = widget.urls[index];
    return Image(
      key: ValueKey<String>(url),
      image: ResizeImage.resizeIfNeeded(
        widget.cacheWidth,
        widget.cacheHeight,
        cachedImageProvider(
          url,
          filename: _cacheFilename(url),
          type: CacheType.storyImage,
          connected: connected,
          fallback: MemoryImage(kTransparentImage),
        ),
      ),
      width: widget.width,
      height: widget.height,
      fit: widget.fit,
      alignment: widget.alignment,
      filterQuality: FilterQuality.low,
      gaplessPlayback: true,
      frameBuilder: widget.fadeIn
          ? (BuildContext context, Widget child, int? frame, bool wasSync) {
              if (wasSync) return child;
              return AnimatedOpacity(
                opacity: frame == null ? 0.0 : 1.0,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                child: child,
              );
            }
          : null,
      errorBuilder:
          (BuildContext context, Object error, StackTrace? stackTrace) {
        if (!mounted) return const SizedBox.shrink();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() => _index++);
        });
        return widget.fallback ?? const SizedBox.shrink();
      },
    );
  }

  String _cacheFilename(String url) {
    return '${widget.cacheName}_${_safeName(url)}.png';
  }

  String _safeName(String url) {
    final String last = Uri.decodeComponent(url.split('/').last);
    return last
        .replaceAll(RegExp(r'\.png$', caseSensitive: false), '')
        .replaceAll(RegExp(r'[^A-Za-z0-9-]'), '_');
  }
}
