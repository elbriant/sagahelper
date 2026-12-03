import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/core/net.dart';
import 'package:sagahelper/providers/provider_retry.dart';

void main() {
  group('dataProviderRetry', () {
    test('no reintenta FormatException', () {
      expect(dataProviderRetry(0, const FormatException('Update gamedata')), isNull);
    });

    test('no reintenta 4xx', () {
      expect(
        dataProviderRetry(
          0,
          const NetException(
            kind: NetErrorKind.http,
            statusCode: 404,
            message: 'HTTP 404',
          ),
        ),
        isNull,
      );
    });

    test('reintenta 5xx y timeouts con el backoff del perfil de datos', () {
      const NetException timeout =
          NetException(kind: NetErrorKind.timeout, message: 'timeout');
      expect(
        dataProviderRetry(0, timeout),
        Duration(milliseconds: (kNetDataBackoff[0] * 1000).round()),
      );
      expect(
        dataProviderRetry(1, timeout),
        Duration(milliseconds: (kNetDataBackoff[1] * 1000).round()),
      );
      expect(
        dataProviderRetry(2, timeout),
        Duration(milliseconds: (kNetDataBackoff[2] * 1000).round()),
      );
      expect(dataProviderRetry(kNetDataBackoff.length, timeout), isNull);
    });
  });
}
