import 'package:flutter/foundation.dart';
import 'package:sagahelper/models/account/account_inventory.dart';
import 'package:sagahelper/models/account/account_operator.dart';
import 'package:sagahelper/models/account/account_profile.dart';

@immutable
class AccountSnapshot {
  const AccountSnapshot({
    required this.profile,
    required this.operators,
    required this.inventory,
    this.ownedSkins = const <String>{},
    this.fetchedAt,
  });

  const AccountSnapshot.empty()
      : profile = const AccountProfile(),
        operators = const <String, AccountOperatorProgress>{},
        inventory = const AccountInventory(),
        ownedSkins = const <String>{},
        fetchedAt = null;

  final AccountProfile profile;
  final Map<String, AccountOperatorProgress> operators;
  final AccountInventory inventory;
  final Set<String> ownedSkins;
  final DateTime? fetchedAt;

  int get operatorCount => operators.length;
}
