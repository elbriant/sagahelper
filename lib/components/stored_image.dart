// ignore_for_file: public_member_api_docs, sort_constructors_first
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:sagahelper/core/cached_image_provider.dart';
import 'package:sagahelper/core/image_fetch_queue.dart';
import 'package:sagahelper/models/config/local_data_manager.dart';
import 'package:sagahelper/providers/connectivity_provider.dart';
import 'package:sagahelper/providers/image_fetch_registry.dart';
import 'package:sagahelper/utils/extensions.dart';
import 'package:transparent_image/transparent_image.dart';

/// Cacheable image that fades in; on load error it stays transparent instead
/// of showing a broken-image icon.
class StoredFadeInImage extends ConsumerWidget {
  const StoredFadeInImage({
    super.key,
    required this.filename,
    required this.imageUrl,
    this.quality = FilterQuality.medium,
    this.width,
    this.height,
    this.type,
    // Scope/prioridad aditivos de la cola de descarga; `null` ⇒ manda el del
    // host dueño de la vista que construye.
    this.scope,
    this.priority,
  });

  final String filename;
  final String imageUrl;
  final double? width;
  final double? height;
  final FilterQuality quality;
  final CacheType? type;

  /// Vista (scope) que pide la imagen; `null` ⇒ el host dueño
  /// (`ImageFetchScopeToken.of(context)`, captura síncrona en el build).
  final Object? scope;

  /// Prioridad inicial en la cola; `null` ⇒ `ImageFetchScope.currentPriority`.
  final ImageFetchPriority? priority;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isConnected = ref.watch(effectiveIsConnectedProvider);

    // Offline: local cache only, no network attempt; web has no filesystem, so
    // it stays transparent.
    if (!isConnected) {
      if (!kIsWeb) {
        final cacheFile = LocalDataManager.localCacheFile(filename, type);
        if (cacheFile.existsSync()) {
          return FadeInImage(
            placeholder: MemoryImage(kTransparentImage),
            image: FileImage(cacheFile),
            // Sin width/height el `Image` interno de `FadeInImage` queda sin
            // constraints y pinta el tamaño intrínseco del archivo.
            width: width,
            height: height,
            filterQuality: quality,
            imageErrorBuilder: (context, error, stackTrace) => Image.memory(
              kTransparentImage,
              width: width,
              height: height,
            ),
          );
        }
      }
      return Image.memory(
        kTransparentImage,
        width: width,
        height: height,
      );
    }

    return FadeInImage(
      placeholder: MemoryImage(kTransparentImage),
      image: cachedImageProvider(
        imageUrl,
        filename: filename,
        type: type,
        // Prioridad/scope capturados en el build. El scope es el del host
        // dueño (`of(context)`), nunca uno global: si otra ruta nos cubre, su
        // pop cancelaría imágenes que este widget aún necesita. Sin host ⇒
        // `null` (la entrada no se cancela).
        priority: priority ?? ImageFetchScope.currentPriority,
        scope: scope ?? ImageFetchScopeToken.of(context),
      ),
      // Reenviar width/height: el `Image` interno no hereda constraints del
      // widget y pintaría el tamaño intrínseco remoto.
      width: width,
      height: height,
      filterQuality: quality,
      imageErrorBuilder: (context, error, stackTrace) => Image.memory(
        kTransparentImage,
        width: width,
        height: height,
      ),
    );
  }
}

class StoredCustomImage extends ConsumerWidget {
  const StoredCustomImage({
    super.key,
    required this.filename,
    required this.imageUrl,
    this.quality = FilterQuality.medium,
    this.fadeInDuration = const Duration(milliseconds: 700),
    this.fadeOutDuration = const Duration(milliseconds: 300),
    this.width,
    this.height,
    this.type,
    this.placeholder,
    this.color,
    this.colorBlendMode,
    this.scale = 1.0,
    this.placeholderColor,
    this.placeholderColorBlendMode,
    this.placeholderOnError = true,
    this.fit,
    this.alignment = Alignment.center,
    this.placeholderFit,
    this.onImageLoaded,
    // Scope/prioridad aditivos de la cola de descarga; `null` ⇒ manda el del
    // host dueño de la vista que construye.
    this.scope,
    this.priority,
  });

  final String filename;
  final String imageUrl;
  final double? width;
  final double? height;
  final FilterQuality quality;
  final CacheType? type;
  final Duration fadeInDuration;
  final Duration fadeOutDuration;
  final ImageProvider<Object>? placeholder;
  final Color? placeholderColor;
  // Si `false`, el error y el offline sin caché pintan `kTransparentImage` en
  // vez del placeholder.
  final bool placeholderOnError;
  final Color? color;
  final BoxFit? fit;
  final BlendMode? colorBlendMode;
  final BlendMode? placeholderColorBlendMode;
  final BoxFit? placeholderFit;

  /// Se llama al decodificar el primer frame (o si ya estaba en caché).
  ///
  /// Permite ocultar un icono de reserva en cuanto la imagen real empieza a
  /// aparecer, sin esperar a que termine el fade in.
  final VoidCallback? onImageLoaded;

  /// will be the same for placeholder
  final double scale;
  final AlignmentGeometry alignment;

  /// Vista (scope) que pide la imagen; `null` ⇒ el host dueño
  /// (`ImageFetchScopeToken.of(context)`, captura síncrona en el build).
  final Object? scope;

  /// Prioridad inicial en la cola; `null` ⇒ `ImageFetchScope.currentPriority`.
  final ImageFetchPriority? priority;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isConnected = ref.watch(effectiveIsConnectedProvider);

    // Offline: local cache only, no network attempt; web has no filesystem, so
    // it falls back to the placeholder (or transparent).
    if (!isConnected) {
      if (!kIsWeb) {
        final cacheFile = LocalDataManager.localCacheFile(filename, type);
        if (cacheFile.existsSync()) {
          final ImageProvider provider = FileImage(cacheFile, scale: scale);
          return _ImageLoadNotifier(
            provider: provider,
            onLoaded: onImageLoaded,
            child: FadeInImage(
              placeholder: !placeholderOnError
                  ? MemoryImage(kTransparentImage, scale: scale)
                  : placeholder ?? MemoryImage(kTransparentImage, scale: scale),
              placeholderColor: placeholderColor,
              image: provider,
              color: color,
              fit: fit,
              width: width,
              height: height,
              colorBlendMode: colorBlendMode,
              placeholderColorBlendMode: placeholderColorBlendMode,
              placeholderFit: placeholderFit,
              filterQuality: quality,
              fadeInDuration: fadeInDuration,
              fadeOutDuration: fadeOutDuration,
              alignment: alignment,
              imageErrorBuilder: (context, error, stackTrace) =>
                  _offlinePlaceholderImage(),
            ),
          );
        }
      }
      return _offlinePlaceholderImage();
    }

    final ImageProvider provider = cachedImageProvider(
      imageUrl,
      filename: filename,
      type: type,
      scale: scale,
      // Prioridad/scope capturados en el build; el scope es el del host
      // dueño del widget (ver `StoredFadeInImage`).
      priority: priority ?? ImageFetchScope.currentPriority,
      scope: scope ?? ImageFetchScopeToken.of(context),
    );
    return _ImageLoadNotifier(
      provider: provider,
      onLoaded: onImageLoaded,
      child: FadeInImage(
        placeholder:
            placeholder ?? MemoryImage(kTransparentImage, scale: scale),
        placeholderColor: placeholderColor,
        image: provider,
        color: color,
        fit: fit,
        // Reenviar width/height también aquí: el `Image` interno no hereda
        // constraints del widget y usaría el tamaño intrínseco.
        width: width,
        height: height,
        colorBlendMode: colorBlendMode,
        placeholderColorBlendMode: placeholderColorBlendMode,
        placeholderFit: placeholderFit,
        filterQuality: quality,
        fadeInDuration: fadeInDuration,
        fadeOutDuration: fadeOutDuration,
        alignment: alignment,
        // placeholderOnError == false ⇒ error online transparente.
        imageErrorBuilder: (context, error, stackTrace) => !placeholderOnError
            ? Image.memory(
                kTransparentImage,
                scale: scale,
                width: width,
                height: height,
              )
            : placeholder.isNull
                ? Image.memory(
                    kTransparentImage,
                    scale: scale,
                    width: width,
                    height: height,
                  )
                : Image(
                    image: placeholder!,
                    width: width,
                    height: height,
                  ),
      ),
    );
  }

  Widget _offlinePlaceholderImage() {
    if (!placeholderOnError || placeholder.isNull) {
      return Image.memory(
        kTransparentImage,
        scale: scale,
        width: width,
        height: height,
      );
    }
    return Image(
      image: placeholder!,
      width: width,
      height: height,
      color: placeholderColor,
      colorBlendMode: placeholderColorBlendMode,
      fit: placeholderFit,
      alignment: alignment,
    );
  }
}

/// Escucha el primer frame de [provider] y avisa una sola vez.
///
/// Comparte la entrada del `ImageCache` con el `FadeInImage`, así que no lanza
/// otra descarga. El aviso se difiere a post-frame para que el padre pueda
/// hacer `setState` aunque la imagen ya estuviera cacheada.
class _ImageLoadNotifier extends StatefulWidget {
  const _ImageLoadNotifier({
    required this.provider,
    required this.onLoaded,
    required this.child,
  });

  final ImageProvider provider;
  final VoidCallback? onLoaded;
  final Widget child;

  @override
  State<_ImageLoadNotifier> createState() => _ImageLoadNotifierState();
}

class _ImageLoadNotifierState extends State<_ImageLoadNotifier> {
  late final DisposableBuildContext<_ImageLoadNotifierState> _buildContext;

  ImageStream? _stream;
  ImageStreamListener? _listener;
  ImageProvider? _listenedProvider;
  bool _notified = false;

  @override
  void initState() {
    super.initState();
    _buildContext = DisposableBuildContext<_ImageLoadNotifierState>(this);
    _listen();
  }

  @override
  void didUpdateWidget(covariant _ImageLoadNotifier oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.provider != widget.provider) {
      _notified = false;
      _listen();
    }
  }

  void _listen() {
    if (widget.onLoaded == null || _notified) return;
    if (_listenedProvider == widget.provider && _stream != null) return;

    _stream?.removeListener(_listener!);
    _listenedProvider = widget.provider;
    // Mismo diferido que el `Image` interno: durante un fling rápido no se
    // resuelve antes de que el tile llegue a ser visible. El wrapper comparte
    // la clave y el `ImageCache` del provider real, así que no duplica el
    // decode.
    final ImageProvider deferred = ScrollAwareImageProvider<Object>(
      context: _buildContext,
      imageProvider: widget.provider,
    );
    final ImageStream stream =
        deferred.resolve(ImageConfiguration.empty);
    _stream = stream;
    _listener ??= ImageStreamListener(
      (ImageInfo info, bool synchronousCall) {
        if (_notified || !mounted) return;
        _notified = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.onLoaded?.call();
        });
      },
      onError: (Object error, StackTrace? stackTrace) {},
    );
    stream.addListener(_listener!);
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener!);
    _buildContext.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
