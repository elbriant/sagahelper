/// ¿Esta entrada de `character_table` es un operador jugable?
///
/// Es el mismo criterio que aplica la lista de operadores: lo que no pasa
/// este filtro (tokens, trampas y operadores no obtenibles) forma parte del
/// catálogo de entidades.
bool isObtainableOperatorEntry(String key, Map<String, dynamic> entry) {
  final Object? subProfession = entry['subProfessionId'];
  if (subProfession is String && subProfession.startsWith('notchar')) return false;
  if (key.startsWith('trap')) return false;
  if (key.startsWith('token')) return false;
  return entry['isNotObtainable'] != true;
}
