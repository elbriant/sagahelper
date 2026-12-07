const String kAccountRosterRoute = '/account/operators';
const String kAccountInventoryRoute = '/account/inventory';
const String kAccountPlayersRoute = '/account/players';

String accountOperatorRoute(String operatorId) {
  return '$kAccountRosterRoute/${Uri.encodeComponent(operatorId)}';
}
