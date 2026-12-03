import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/models/errors.dart';
import 'package:sagahelper/models/server_state.dart';
import 'package:sagahelper/providers/gamedata_recovery.dart';

void main() {
  group('shouldDownloadGamedata', () {
    test('relanza la descarga si el servidor quedó en error', () {
      expect(
        shouldDownloadGamedata(DataState.error, const FormatException('extra')),
        isTrue,
      );
    });

    test('relanza la descarga si hay una actualización pendiente', () {
      expect(shouldDownloadGamedata(DataState.hasUpdate, null), isTrue);
    });

    test('relanza si falta el gamedata aunque el servidor esté al día', () {
      expect(
        shouldDownloadGamedata(
          DataState.upToDate,
          const FormatException(kMissingGamedataMessage),
        ),
        isTrue,
      );
    });

    test('deja reintentar a los providers para un error de extra', () {
      expect(
        shouldDownloadGamedata(
          DataState.upToDate,
          const FormatException('Enemy data not available'),
        ),
        isFalse,
      );
    });

    test('no relanza en estados estables o en curso', () {
      for (final DataState state in <DataState>[
        DataState.unknown,
        DataState.fetching,
        DataState.downloading,
        DataState.upToDate,
      ]) {
        expect(shouldDownloadGamedata(state, null), isFalse, reason: '$state');
      }
    });
  });
}
