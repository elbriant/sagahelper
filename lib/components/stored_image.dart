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
  final ImageProvider<Object>? placeholder;
  final Color? placeholderColor;
  // Si `false`, el `imageErrorBuilder` online pinta `kTransparentImage` en vez
  // del placeholder ⇒ la silueta solo se ve en la rama offline.
  final bool placeholderOnError;
  final Color? color;
  final BoxFit? fit;
  final BlendMode? colorBlendMode;
  final BlendMode? placeholderColorBlendMode;
  final BoxFit? placeholderFit;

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
    // it falls back to the placeholder.
    if (!isConnected) {
      if (!kIsWeb) {
        final cacheFile = LocalDataManager.localCacheFile(filename, type);
        if (cacheFile.existsSync()) {
          return FadeInImage(
            placeholder: placeholder ?? MemoryImage(kTransparentImage, scale: scale),
            placeholderColor: placeholderColor,
            image: FileImage(cacheFile, scale: scale),
            color: color,
            fit: fit,
            width: width,
            height: height,
            colorBlendMode: colorBlendMode,
            placeholderColorBlendMode: placeholderColorBlendMode,
            placeholderFit: placeholderFit,
            filterQuality: quality,
            alignment: alignment,
            imageErrorBuilder: (context, error, stackTrace) => placeholder.isNull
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
          );
        }
      }
      return placeholder.isNull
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
            );
    }

    return FadeInImage(
      placeholder: placeholder ?? MemoryImage(kTransparentImage, scale: scale),
      placeholderColor: placeholderColor,
      image: cachedImageProvider(
        imageUrl,
        filename: filename,
        type: type,
        scale: scale,
        // Prioridad/scope capturados en el build; el scope es el del host
        // dueño del widget (ver `StoredFadeInImage`).
        priority: priority ?? ImageFetchScope.currentPriority,
        scope: scope ?? ImageFetchScopeToken.of(context),
      ),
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
      alignment: alignment,
      // placeholderOnError == false ⇒ error online transparente; la silueta
      // solo se pinta en la rama offline.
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
    );
  }
}
