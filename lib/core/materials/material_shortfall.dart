import 'package:sagahelper/models/account/account_inventory.dart';
import 'package:sagahelper/models/materials/material_bag.dart';

/// MaterialBag con lo que falta para cubrir [required] con [inventory].
/// Los items que ya alcanzan no aparecen; LMD/EXP usan la misma regla.
MaterialBag missingMaterialBag(
  MaterialBag required,
  AccountInventory inventory, {
  int? expAvailable,
}) {
  final Map<String, int> missingItems = <String, int>{};
  for (final MapEntry<String, int> entry in required.items.entries) {
    final int missing = entry.value - inventory.countOf(entry.key);
    if (missing > 0) missingItems[entry.key] = missing;
  }
  return MaterialBag(
    items: missingItems,
    lmd: _missing(required.lmd, inventory.lmd),
    exp: _missing(required.exp, expAvailable ?? inventory.availableExp),
  );
}

int _missing(int required, int available) {
  final int missing = required - available;
  return missing > 0 ? missing : 0;
}
