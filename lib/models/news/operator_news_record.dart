/// Registro de los operadores conocidos por servidor y versión.
///
/// Guarda el conjunto de ids de operadores de la última versión vista para
/// poder marcar como nuevos los que aparecieron en la siguiente.
class OperatorNewsRecord {
  const OperatorNewsRecord({
    required this.version,
    required this.knownIds,
    required this.newIds,
  });

  /// Versión de gamedata con la que se calculó el registro.
  final String version;

  /// Ids de operadores de esa versión.
  final Set<String> knownIds;

  /// Ids que no estaban en la versión anterior.
  final Set<String> newIds;

  Map<String, dynamic> toJson() => {
        'version': version,
        'known': knownIds.toList(),
        'news': newIds.toList(),
      };

  /// Lee un registro guardado. Un valor corrupto (tipos distintos o lista de
  /// ids vacía) se descarta: se trata como si no hubiera registro.
  static OperatorNewsRecord? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final Object? version = raw['version'];
    final Object? known = raw['known'];
    final Object? news = raw['news'];
    if (version is! String || known is! List || news is! List) return null;
    final Set<String> knownIds = known.whereType<String>().toSet();
    if (knownIds.isEmpty) return null;
    return OperatorNewsRecord(
      version: version,
      knownIds: knownIds,
      newIds: news.whereType<String>().toSet(),
    );
  }
}

/// Calcula el registro a partir del anterior.
///
/// - Sin registro previo: se crea con los ids actuales y sin "news" (la
///   primera vez no hay una versión anterior con la que comparar).
/// - Misma versión: el registro no cambia (reconstruir la lista no genera news).
/// - Versión distinta: los ids que no estaban en la versión anterior son los nuevos.
///
/// Un [currentIds] vacío devuelve el registro anterior sin tocarlo: un parseo
/// vacío no puede borrar la base de comparación.
OperatorNewsRecord? reconcileOperatorNews({
  required OperatorNewsRecord? previous,
  required String version,
  required Set<String> currentIds,
}) {
  if (currentIds.isEmpty) return previous;
  if (previous == null) {
    return OperatorNewsRecord(
      version: version,
      knownIds: currentIds,
      newIds: const {},
    );
  }
  if (previous.version == version) return previous;
  return OperatorNewsRecord(
    version: version,
    knownIds: currentIds,
    newIds: currentIds.difference(previous.knownIds),
  );
}
