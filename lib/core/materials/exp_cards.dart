/// Reparte [exp] en tarjetas de EXP.
///
/// Usa primero las tarjetas más grandes y remata con la más pequeña
/// redondeando hacia arriba: el desperdicio máximo es el valor de la tarjeta
/// pequeña menos uno.
///
/// [cardValues] va de id de item a EXP que aporta (2001→200, 2002→400…).
Map<String, int> expCardsFor(int exp, Map<String, int> cardValues) {
  if (exp <= 0) return const {};

  final List<MapEntry<String, int>> cards = cardValues.entries
      .where((MapEntry<String, int> card) => card.value > 0)
      .toList()
    ..sort((MapEntry<String, int> a, MapEntry<String, int> b) => b.value.compareTo(a.value));
  if (cards.isEmpty) return const {};

  final Map<String, int> result = {};
  int missing = exp;

  for (final MapEntry<String, int> card in cards) {
    while (missing >= card.value) {
      result[card.key] = (result[card.key] ?? 0) + 1;
      missing -= card.value;
    }
  }

  if (missing > 0) {
    final MapEntry<String, int> smallest = cards.last;
    result[smallest.key] = (result[smallest.key] ?? 0) + (missing / smallest.value).ceil();
  }

  return result;
}
