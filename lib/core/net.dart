import 'dart:async';

import 'package:http/http.dart' as http;

enum NetErrorKind {
  timeout,

  http,

  network,
}

class NetException implements Exception {
  const NetException({
    required this.kind,
    required this.message,
    this.statusCode,
    this.url,
    this.cause,
  });

  final NetErrorKind kind;

  final int? statusCode;

  final String message;

  final String? url;

  final Object? cause;

  @override
  String toString() {
    final status = statusCode != null ? ' (HTTP $statusCode)' : '';
    final where = url != null ? ' — $url' : '';
    return 'NetException[${kind.name}]$status: $message$where';
  }
}

/// Perfil **imágenes**: 10 s por intento; los reintentos (2, backoff 0,5/1 s)
/// los aplica `ImageFetchQueue`.
const Duration kNetImageTimeout = Duration(seconds: 10);
const int kNetImageRetries = 2;
const List<double> kNetImageBackoff = [0.5, 1.0];

/// Perfil **datos**: 15 s por intento × 3 reintentos (backoff 0,5 / 1 / 2 s).
const Duration kNetDataTimeout = Duration(seconds: 15);
const int kNetDataRetries = 3;
const List<double> kNetDataBackoff = [0.5, 1.0, 2.0];

/// Perfil **gamedata**: 60 s sin progreso por archivo, sin límite total.
const Duration kNetDownloadIdleTimeout = Duration(seconds: 60);

/// Perfil **descarga web**: los archivos grandes (enemy_database 11–16 MB) no
/// caben en el perfil de datos de 15 s en conexiones lentas. Un timeout amplio
/// y sin reintentos evita repetir la descarga completa desde cero.
const Duration kNetWebDownloadTimeout = Duration(minutes: 10);
const int kNetWebDownloadRetries = 0;
const List<double> kNetWebDownloadBackoff = <double>[];

/// Ejecuta **un solo intento** con [timeout] y clasificación de red:
/// 4xx/5xx ⇒ [NetException] http (quien llama decide si reintenta con
/// [isRetryableNetError]); timeout/transporte ⇒ timeout/network; cualquier
/// otro error se propaga tal cual, sin clasificar.
Future<T> netAttempt<T>(
  Future<T> Function() fn, {
  required Duration timeout,
  String? url,
}) async {
  try {
    final result = await fn().timeout(timeout);
    if (result is http.Response && result.statusCode >= 400) {
      // Se lanza dentro del try para pasar por la clasificación de red.
      throw NetException(
        kind: NetErrorKind.http,
        statusCode: result.statusCode,
        message: 'HTTP ${result.statusCode}',
        url: url,
      );
    }
    return result;
  } on Exception catch (error) {
    final net = _classify(error, url: url);
    if (net == null) {
      rethrow;
    }
    throw net;
  }
}

/// Ejecuta [fn] con timeout por intento y reintentos solo para fallos
/// transitorios; al agotar propaga el último error como [NetException].
Future<T> withRetry<T>(
  Future<T> Function() fn, {
  required Duration timeout,
  required int retries,
  List<double>? backoff,
  String? url,
}) async {
  final delays = backoff ?? const <double>[];
  NetException? last;

  for (var attempt = 0; attempt <= retries; attempt++) {
    if (attempt > 0) {
      final index = attempt - 1;
      final seconds =
          index < delays.length ? delays[index] : (delays.isEmpty ? 0.5 : delays.last);
      await Future<void>.delayed(Duration(milliseconds: (seconds * 1000).round()));
    }
    try {
      return await netAttempt(fn, timeout: timeout, url: url);
    } on Exception catch (error) {
      final net = _classify(error, url: url);
      if (net == null) {
        rethrow;
      }
      if (!isRetryableNetError(net)) {
        throw net;
      }
      last = net;
    }
  }

  throw last!;
}

/// `true` si [error] es reintentable: timeout, red o 5xx; los 4xx no.
bool isRetryableNetError(NetException error) {
  switch (error.kind) {
    case NetErrorKind.timeout:
    case NetErrorKind.network:
      return true;
    case NetErrorKind.http:
      return error.statusCode == null || error.statusCode! >= 500;
  }
}

/// Convierte un error en [NetException]; `null` si no es de red reconocible.
NetException? _classify(Object error, {String? url}) {
  if (error is NetException) return error;
  if (error is TimeoutException) {
    return NetException(kind: NetErrorKind.timeout, message: '$error', url: url, cause: error);
  }
  if (error is http.ClientException) {
    return NetException(kind: NetErrorKind.network, message: '$error', url: url, cause: error);
  }
  // Los errores de dart:io se detectan por nombre de tipo para no arrastrar
  // `dart:io` a la compilación web; `package:http` suele envolverlos.
  final name = error.runtimeType.toString();
  if (name.contains('SocketException') ||
      name.contains('HttpException') ||
      name.contains('TlsException') ||
      name.contains('WebException')) {
    return NetException(kind: NetErrorKind.network, message: '$error', url: url, cause: error);
  }
  return null;
}
