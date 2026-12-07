import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/core/server_time.dart';
import 'package:sagahelper/providers/server_provider.dart';

void main() {
  final DateTime utc = DateTime.utc(2026, 12, 5, 12);

  test('TW uses UTC+8 wall clock', () {
    expect(serverWallClock(utc, Server.tw), DateTime.utc(2026, 12, 5, 20));
    expect(serverResetTime(utc, Server.tw), DateTime.utc(2026, 12, 4, 20));
  });

  test('EN reset stays at 11:00 UTC', () {
    expect(serverWallClock(utc, Server.en), DateTime.utc(2026, 12, 5, 5));
    expect(serverResetTime(utc, Server.en), DateTime.utc(2026, 12, 5, 11));
  });

  test('JP and CN reset use their own offsets', () {
    expect(serverResetTime(utc, Server.jp), DateTime.utc(2026, 12, 4, 19));
    expect(serverResetTime(utc, Server.cn), DateTime.utc(2026, 12, 4, 20));
  });

  test('reset advances when the server wall date changes', () {
    expect(
      serverResetTime(DateTime.utc(2026, 12, 6, 0), Server.en),
      DateTime.utc(2026, 12, 5, 11),
    );
    expect(
      serverResetTime(DateTime.utc(2026, 12, 7, 0), Server.en),
      DateTime.utc(2026, 12, 6, 11),
    );
  });
}
