import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:sagahelper/core/png_sanitizer.dart';

/// Límite de descarga (red). Corta payloads absurdos antes de leerlos enteros.
const int kSanitizedImageMaxDownloadBytes = 32 * 1024 * 1024;

/// Límite del payload ya saneado. Red de seguridad: si tras quitar metadatos
/// sigue siendo enorme, se considera no cargable.
const int kSanitizedImageMaxDecodedBytes = 8 * 1024 * 1024;

/// `ImageProvider` de red con **saneado de PNG** y topes de tamaño.
///
/// Sustituto directo de `NetworkImage` en móvil:
///
/// ```dart
/// Image(image: SanitizedNetworkImage(url))
/// Image(image: ResizeImage(SanitizedNetworkImage(url), width: 1080))
/// ```
///
/// Un PNG con metadatos enormes bloquea el isolate principal al decodificarlo;
/// por eso la descarga acotada y el saneado ([stripPngMetadata]) corren en un
/// isolate aparte vía [compute] y solo cruzan los bytes limpios.
///
/// En web no debe usarse: `dart:io` no está disponible en runtime. Los call
/// sites hacen `kIsWeb ? NetworkImage(url) : SanitizedNetworkImage(url)` (el
/// navegador ya sanea y el `<img>` no necesita CORS).
///
/// El tamaño de decodificación se controla envolviendo con [ResizeImage]
/// (`cacheWidth`), igual que con cualquier `ImageProvider`.
@immutable
class SanitizedNetworkImage extends ImageProvider<SanitizedNetworkImage> {
  const SanitizedNetworkImage(
    this.url, {
    this.scale = 1.0,
    this.maxDownloadBytes = kSanitizedImageMaxDownloadBytes,
    this.maxDecodedBytes = kSanitizedImageMaxDecodedBytes,
  });

  final String url;
  final double scale;
  final int maxDownloadBytes;
  final int maxDecodedBytes;

  @override
  Future<SanitizedNetworkImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<SanitizedNetworkImage>(this);

  @override
  ImageStreamCompleter loadImage(
    SanitizedNetworkImage key,
    ImageDecoderCallback decode,
  ) {
    return MultiFrameImageStreamCompleter(
      codec: _loadAsync(key, decode),
      scale: key.scale,
      debugLabel: key.url,
      informationCollector: () => <DiagnosticsNode>[
        DiagnosticsProperty<ImageProvider>('Image provider', this),
        DiagnosticsProperty<String>('URL', key.url),
        DiagnosticsProperty<int>('Máx. descarga (B)', key.maxDownloadBytes),
        DiagnosticsProperty<int>('Máx. saneado (B)', key.maxDecodedBytes),
      ],
    );
  }

  Future<ui.Codec> _loadAsync(
    SanitizedNetworkImage key,
    ImageDecoderCallback decode,
  ) async {
    final Uint8List? bytes = await compute(
      _fetchSanitizedImageBytes,
      <Object?>[key.url, key.maxDownloadBytes, key.maxDecodedBytes],
    );
    if (bytes == null) {
      throw Exception('No se pudo cargar la imagen (${key.url})');
    }
    final ui.ImmutableBuffer buffer =
        await ui.ImmutableBuffer.fromUint8List(bytes);
    return decode(buffer);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SanitizedNetworkImage &&
        other.url == url &&
        other.scale == scale &&
        other.maxDownloadBytes == maxDownloadBytes &&
        other.maxDecodedBytes == maxDecodedBytes;
  }

  @override
  int get hashCode =>
      Object.hash(url, scale, maxDownloadBytes, maxDecodedBytes);

  @override
  String toString() => '${objectRuntimeType(this, 'SanitizedNetworkImage')}("$url", scale: $scale)';
}

/// Punto de entrada para `compute`: descarga acotada + saneado PNG.
///
/// Debe ser una función top-level: `compute` la ejecuta en otro isolate y un
/// closure capturaría el `_AsyncCompleter` del llamante, que Dart rechaza por
/// no ser enviable.
Future<Uint8List?> _fetchSanitizedImageBytes(List<Object?> args) async {
  final String url = args[0]! as String;
  final int maxDownloadBytes = args[1]! as int;
  final int maxDecodedBytes = args[2]! as int;

  final Uint8List? raw = await _downloadBytesCapped(url, maxDownloadBytes);
  if (raw == null) return null;

  final Uint8List clean = stripPngMetadata(raw);
  if (clean.lengthInBytes > maxDecodedBytes) return null;

  return clean;
}

/// GET con corte de tamaño (Content-Length y acumulado) y timeouts.
Future<Uint8List?> _downloadBytesCapped(String url, int maxBytes) async {
  final HttpClient client = HttpClient();
  try {
    final HttpClientRequest request = await client
        .getUrl(Uri.parse(url))
        .timeout(const Duration(seconds: 15));
    final HttpClientResponse response =
        await request.close().timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) return null;
    if (response.contentLength > maxBytes) return null;

    final BytesBuilder builder = BytesBuilder(copy: false);
    int total = 0;
    await for (final List<int> chunk
        in response.timeout(const Duration(seconds: 30))) {
      total += chunk.length;
      if (total > maxBytes) return null;
      builder.add(chunk);
    }
    return builder.takeBytes();
  } catch (_) {
    return null;
  } finally {
    client.close(force: true);
  }
}
