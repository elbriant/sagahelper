import 'package:sagahelper/core/net.dart';

/// Política de reintento de los `FutureProvider` que leen datos.
///
/// Los `FormatException` de gamedata ausente/corrupta y los 4xx no se
/// reintentan: repetirlos re-parsea megas o empeora el throttle. Los fallos
/// transitorios siguen el perfil de datos ([kNetDataBackoff]).
Duration? dataProviderRetry(int retryCount, Object error) {
  if (error is FormatException) return null;
  if (error is NetException &&
      error.kind == NetErrorKind.http &&
      (error.statusCode ?? 500) < 500) {
    return null;
  }
  if (retryCount >= kNetDataBackoff.length) return null;
  return Duration(milliseconds: (kNetDataBackoff[retryCount] * 1000).round());
}
