class NoCacheException implements Exception {
  final String cause;
  final Object? error;

  NoCacheException({
    this.error,
    this.cause = 'No cache',
  });
}

/// Mensaje del error que lanzan los providers cuando no hay gamedata del
/// servidor en el dispositivo.
const String kMissingGamedataMessage = 'Update gamedata';

/// ¿Este error es el de "no hay gamedata"?
bool isMissingGamedataError(Object? error) {
  return error is FormatException && error.message == kMissingGamedataMessage;
}
