import 'package:sagahelper/core/net.dart';

/// `FormatException.message` es `dynamic`: se convierte a texto para no
/// devolver un tipo no-String a la UI.
String formatExceptionMessage(FormatException error) {
  final Object? message = error.message as Object?;
  return message == null ? 'The data is invalid.' : message.toString();
}

/// Mensaje corto y comprensible para el usuario a partir de un error.
///
/// Los detalles técnicos (DioException, stack, HTTP) no se muestran nunca en
/// release: solo un mensaje y la sugerencia de reintentar.
String friendlyErrorMessage(Object? error) {
  if (error is NetException) {
    switch (error.kind) {
      case NetErrorKind.timeout:
        return 'The server took too long to answer.';
      case NetErrorKind.network:
        return 'No internet connection.';
      case NetErrorKind.http:
        final int? status = error.statusCode;
        if (status != null && status >= 500) {
          return 'The server is having problems (HTTP $status).';
        }
        if (status != null) {
          return 'The data is not available (HTTP $status).';
        }
        return 'The server rejected the request.';
    }
  }

  if (error is FormatException) {
    return formatExceptionMessage(error);
  }

  // Los errores de descarga nativa vienen de dio/flowder: se detectan por
  // nombre para no arrastrar `dart:io` a la compilación web.
  final String name = error?.runtimeType.toString() ?? '';
  if (name.contains('DioException') ||
      name.contains('SocketException') ||
      name.contains('ClientException') ||
      name.contains('WebException')) {
    return 'No internet connection.';
  }

  return 'Something went wrong.';
}
