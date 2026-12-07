import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Fallback de la flecha atrás de la ficha de operador. La ruta de cuenta lo
/// sobreescribe para volver a su roster en un deep link/F5.
final operatorInfoBackRouteProvider = Provider<String>(
  (ref) => '/operators',
);
