import 'dart:io' show File;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show SynchronousFuture, kIsWeb;
import 'package:flutter/material.dart';

import 'package:sagahelper/core/image_fetch_queue.dart';
import 'package:sagahelper/models/config/local_data_manager.dart';

/// Devuelve el [ImageProvider] para [url]; los call sites solo pasan
/// [filename]/[type] y el disco se toca aquí, únicamente en IO.
///
/// * **web** → [NetImage] sin disco; la caché HTTP del navegador (ETag de
///   `raw.githubusercontent`) hace de almacenamiento. La rama IO se elimina en
///   compilación (`kIsWeb` es constante → dart2js la poda).
/// * **IO (móvil)** → fichero cacheado no vacío → [FileImage] (misma
///   semántica "descarga una vez y relee del disco" de `NetworkToFileImage`);
///   sin caché → [NetImage], que descarga y guarda el fichero.
///
/// El fetch de [NetImage] va por la cola global `ImageFetchQueue`; al agotar
/// los reintentos, la `NetException` sube al `ImageStream` y el
/// `imageErrorBuilder` de `stored_image` pinta el estado de error.
///
/// Con [connected] a `false` (sin conexión) no se toca la red: archivo
/// cacheado en disco → [FileImage] (solo IO); si no existe o es web →
/// [fallback] (placeholder).
ImageProvider cachedImageProvider(
  String url, {
  required String filename,
  CacheType? type,
  double scale = 1.0,
  bool connected = true,
  ImageProvider fallback = const AssetImage('assets/placeholders/original.png'),
  // Prioridad/scope aditivos. `priority == null` ⇒ manda lo estático
  // (`ImageFetchScope.currentPriority`), capturado síncronamente en el build
  // que construye este provider; `scope == null` ⇒ la entrada no se cancela.
  // Ninguno forma parte de `==`/`hashCode`.
  ImageFetchPriority? priority,
  Object? scope,
}) {
  final effectivePriority = priority ?? ImageFetchScope.currentPriority;
  if (!connected) {
    // Web no tiene filesystem: nunca hay archivo cacheado → placeholder.
    if (kIsWeb) return fallback;
    final file = LocalDataManager.localCacheFile(filename, type);
    if (file.existsSync()) return FileImage(file, scale: scale);
    return fallback;
  }
  if (kIsWeb) {
    return NetImage(
      url,
      scale: scale,
      priority: effectivePriority,
      scope: scope,
    );
  }
  final file = LocalDataManager.localCacheFile(filename, type);
  if (file.existsSync() && file.lengthSync() > 0) {
    return FileImage(file, scale: scale);
  }
  return NetImage(
    url,
    scale: scale,
    cacheFile: file,
    priority: effectivePriority,
    scope: scope,
  );
}

/// `ImageProvider` cuyo fetch pasa por la cola global `ImageFetchQueue`
/// (límite de descargas simultáneas, dedup por URL, prioridad por viewport y
/// scope de vista); al agotar, la excepción sube al `ImageStream` →
/// `imageErrorBuilder` → tile en su estado de error.
///
/// La igualdad por valor (url + escala + fichero) mantiene la deduplicación
/// en el `ImageCache`: reconstruir el widget con la misma url no vuelve a
/// descargar. `priority`/`scope` **no** forman parte de `==`/`hashCode`: la
/// prioridad efectiva la promueve `ImageFetchQueue.registerScope`.
class NetImage extends ImageProvider<NetImage> {
  const NetImage(
    this.url, {
    this.scale = 1.0,
    this.cacheFile,
    this.priority = ImageFetchPriority.visible,
    this.scope,
  });

  /// URL de la imagen.
  final String url;

  /// Igual que `NetworkImage.scale`.
  final double scale;

  /// Solo IO: fichero de caché local (`null` en web).
  final File? cacheFile;

  /// Prioridad inicial en la cola de descarga (capturada síncronamente en la
  /// construcción; `cachedImageProvider()` resuelve `null` →
  /// `ImageFetchScope.currentPriority`). **No** forma parte de `==`/`hashCode`:
  /// la dedup del `ImageCache` se mantiene.
  final ImageFetchPriority priority;

  /// Vista (scope) que pidió la imagen; `null` ⇒ sin host, la entrada no se
  /// cancela. Tampoco forma parte de `==`/`hashCode`.
  final Object? scope;

  @override
  Future<NetImage> obtainKey(ImageConfiguration configuration) {
    return SynchronousFuture<NetImage>(this);
  }

  /// Registra la vista que **resuelve** esta URL ANTES de delegar en el flujo
  /// normal (idempotente: `Set.add`), de modo que una URL compartida entre
  /// vistas (grid→ficha del mismo operador) quede registrada en ambas y
  /// `releaseScope` no la cancele mientras viva cualquiera. Se registra al
  /// resolver, **no** sólo en el despacho: cubre una segunda vista que resuelve
  /// con la imagen ya en cola/cargando (con caché caliente `loadImage` ni se
  /// invocaría).
  ///
  /// `ImageProvider.resolve()` es `@nonVirtual` en Flutter 3.41 ⇒ overridearlo
  /// dispara `INVALID_OVERRIDE_OF_NON_VIRTUAL_MEMBER` de `dart analyze`. Se
  /// hook-ea aquí, el punto de extensión documentado por el framework, invocado
  /// **síncronamente dentro de `resolve()`** (obtainKey devuelve
  /// `SynchronousFuture`), antes de consultar el `ImageCache` y de llamar a
  /// `loadImage`.
  @override
  void resolveStreamForKey(
    ImageConfiguration configuration,
    ImageStream stream,
    NetImage key,
    ImageErrorListener handleError,
  ) {
    ImageFetchQueue.instance.registerScope(
      key.url,
      key.scope,
      key.priority,
    );
    // Ghost del `ImageCache`: `_pendingImages` sólo se retira en el ÉXITO
    // (image_cache.dart, listener de `putIfAbsent`); si la entrada de cola murió
    // cancelada (tile fuera de cacheExtent → `releaseScope` → `_cancel` →
    // `completeError`), el pendiente queda para siempre y todo `resolve()`
    // posterior recibe el completer ya fallido: el widget nuevo no ve el error
    // ni vuelve a descargar (skeleton eterno). Si no hay entrada viva y el
    // caché sólo conserva ese pendiente, se purga para que `loadImage` vuelva a
    // la cola. Los casos sanos no se tocan: en vuelo la entrada existe;
    // completada, el pendiente ya se retiró (`status.pending == false`).
    if (!ImageFetchQueue.instance.hasEntry(key.url)) {
      final ImageCacheStatus status =
          PaintingBinding.instance.imageCache.statusForKey(key);
      if (status.pending) {
        PaintingBinding.instance.imageCache.evict(key);
      }
    }
    super.resolveStreamForKey(configuration, stream, key, handleError);
  }

  @override
  ImageStreamCompleter loadImage(NetImage key, ImageDecoderCallback decode) {
    return MultiFrameImageStreamCompleter(
      codec: _loadAsync(key, decode),
      scale: key.scale,
      debugLabel: key.url,
    );
  }

  Future<ui.Codec> _loadAsync(NetImage key, ImageDecoderCallback decode) async {
    final bytes = await _loadBytes(key);
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    return decode(buffer);
  }

  Future<Uint8List> _loadBytes(NetImage key) async {
    final file = key.cacheFile;
    if (file != null) {
      // IO: con fichero cacheado no se toca la red (paridad con
      // NetworkToFileImage y con la rama offline de stored_image).
      if (file.existsSync()) {
        try {
          final cached = await file.readAsBytes();
          if (cached.isNotEmpty) return cached;
        } catch (_) {
          // Fichero ilegible: se vuelve a descargar.
        }
      }
      final bytes = await _fetch(key);
      try {
        // Guarda para las próximas cargas; un fallo de escritura (disco
        // lleno/permisos) no debe tumbar la imagen: ya la tenemos en memoria.
        await file.writeAsBytes(bytes, flush: true);
      } catch (_) {/* La imagen ya está en memoria. */}
      return bytes;
    }
    return _fetch(key);
  }

  /// Único punto de paso de descarga de imágenes: cola global con límite de
  /// concurrencia, dedup por URL y prioridad/scope de la vista que la pide.
  /// Sin scope la entrada no se cancela con la muerte de una ruta.
  Future<Uint8List> _fetch(NetImage key) {
    return ImageFetchQueue.instance.fetch(
      key.url,
      priority: key.priority,
      scope: key.scope,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NetImage &&
          runtimeType == other.runtimeType &&
          url == other.url &&
          scale == other.scale &&
          cacheFile?.path == other.cacheFile?.path;

  @override
  int get hashCode => Object.hash(url, scale, cacheFile?.path);
}
