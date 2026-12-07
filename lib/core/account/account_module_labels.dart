/// Etiquetas cortas de los módulos comprados, sin el módulo ORIGINAL.
///
/// `uniequip` usa `typeName1 = ORIGINAL` para el módulo base; la cuenta lo
/// incluye siempre con nivel 1 y no aporta información al jugador.
List<String> accountModuleLabels(
  Map<String, int> moduleStages,
  Map<String, dynamic>? equipDict,
) {
  final List<String> result = <String>[];
  for (final MapEntry<String, int> entry in moduleStages.entries) {
    if (entry.value <= 0) continue;
    final Object? raw = equipDict?[entry.key];
    if (raw is! Map) continue;

    final String type1 = '${raw['typeName1'] ?? ''}'.trim();
    if (type1.toUpperCase() == 'ORIGINAL') continue;

    final String type2 = '${raw['typeName2'] ?? ''}'.trim();
    final String code = type2.isNotEmpty ? type2 : type1;
    if (code.isEmpty) continue;

    result.add('$code${entry.value}');
  }
  return result;
}
