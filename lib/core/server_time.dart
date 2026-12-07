import 'package:sagahelper/providers/server_provider.dart';

/// Reloj de pared del servidor representado como UTC "falso": se suma el
/// offset y se leen sus campos, sin convertir a local.
DateTime serverWallClock(DateTime utcNow, Server server) {
  return utcNow.add(Duration(hours: server.utcOffsetHours));
}

/// Instante UTC del reset de las 04:00 del día de pared actual del servidor.
///
/// Puede quedar en el pasado; la UI de Home ya compara y suma un día cuando
/// hace falta. No modela DST.
DateTime serverResetTime(DateTime utcNow, Server server) {
  final DateTime wall = serverWallClock(utcNow, server);
  final DateTime wallMidnight = DateTime.utc(wall.year, wall.month, wall.day);
  final DateTime resetWall = wallMidnight.add(const Duration(hours: 4));
  return resetWall.subtract(Duration(hours: server.utcOffsetHours));
}
