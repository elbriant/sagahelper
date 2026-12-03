import 'package:flutter/foundation.dart';

/// Bolsa de materiales: ids de item → cantidad, más LMD y EXP.
///
/// Los costes del gamedata traen el LMD como un item de tipo `GOLD`: aquí se
/// separa para poder mostrarlo como moneda y no como material.
@immutable
class MaterialBag {
  const MaterialBag({
    this.items = const {},
    this.lmd = 0,
    this.exp = 0,
  });

  static const MaterialBag empty = MaterialBag();

  /// Cantidad de cada item (id de gamedata).
  final Map<String, int> items;

  /// LMD (moneda).
  final int lmd;

  /// EXP (experiencia de nivel).
  final int exp;

  bool get isEmpty => items.isEmpty && lmd == 0 && exp == 0;

  /// Suma de dos bolsas: no muta ninguna de las dos.
  MaterialBag operator +(MaterialBag other) {
    return MaterialBag(
      items: {
        ...items,
        for (final MapEntry<String, int> entry in other.items.entries)
          entry.key: (items[entry.key] ?? 0) + entry.value,
      },
      lmd: lmd + other.lmd,
      exp: exp + other.exp,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MaterialBag &&
      other.lmd == lmd &&
      other.exp == exp &&
      mapEquals(other.items, items);

  @override
  int get hashCode => Object.hash(lmd, exp, Object.hashAllUnordered(items.entries.map((e) => '${e.key}:${e.value}')));

  @override
  String toString() => 'MaterialBag(items: $items, lmd: $lmd, exp: $exp)';
}
