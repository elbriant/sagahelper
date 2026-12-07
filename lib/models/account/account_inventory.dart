import 'package:flutter/foundation.dart';

abstract final class AccountItemId {
  static const String lmd = '4001';
  static const String originitePrime = '4002';
  static const String orundum = '4003';
  static const String yellowCert = '4004';
  static const String greenCert = '4005';
  static const String socialPoint = 'SOCIAL_PT';
  static const String sanity = 'AP_GAMEPLAY';
  static const String exp = '5001';
  static const String practiceTicket = '6001';
  static const String recruitLicense = '7001';
}

@immutable
class AccountInventory {
  const AccountInventory({
    this.items = const <String, int>{},
    this.basicInventory = const <String, int>{},
  });

  final Map<String, int> items;
  final Map<String, int> basicInventory;

  int countOf(String itemId) {
    return items[itemId] ?? basicInventory[itemId] ?? 0;
  }

  int get lmd => countOf(AccountItemId.lmd);

  int get availableExp => countOf(AccountItemId.exp);
}
