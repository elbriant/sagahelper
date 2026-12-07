import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/core/materials/material_shortfall.dart';
import 'package:sagahelper/models/account/account_inventory.dart';
import 'package:sagahelper/models/materials/material_bag.dart';

void main() {
  test('missingMaterialBag subtracts items, LMD and EXP', () {
    const MaterialBag required = MaterialBag(
      items: <String, int>{'30012': 10, '30013': 2},
      lmd: 1000,
      exp: 500,
    );
    const AccountInventory inventory = AccountInventory(
      items: <String, int>{'30012': 4, '30013': 5},
      basicInventory: <String, int>{AccountItemId.lmd: 300},
    );

    final MaterialBag missing = missingMaterialBag(
      required,
      inventory,
      expAvailable: 200,
    );

    expect(missing.items, <String, int>{'30012': 6});
    expect(missing.lmd, 700);
    expect(missing.exp, 300);
  });

  test('missingMaterialBag is empty when the inventory covers everything', () {
    const MaterialBag required = MaterialBag(
      items: <String, int>{'30012': 1},
      lmd: 10,
      exp: 10,
    );
    const AccountInventory inventory = AccountInventory(
      items: <String, int>{'30012': 2},
      basicInventory: <String, int>{AccountItemId.lmd: 20},
    );

    expect(
      missingMaterialBag(required, inventory, expAvailable: 20).isEmpty,
      isTrue,
    );
  });
}
