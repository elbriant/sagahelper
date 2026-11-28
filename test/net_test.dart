// Fase R26: tests unitarios del helper de conexión `lib/core/net.dart`
// (timeouts + reintentos + errores tipados). Tiempos cortos (50–200 ms) para
// que el suite sea rápido.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sagahelper/core/net.dart';

void main() {
  group('withRetry', () {
    test('fallos transitorios → reintenta → éxito', () async {
      var attempts = 0;
      final stopwatch = Stopwatch()..start();

      final response = await withRetry<http.Response>(
        () async {
          attempts += 1;
          if (attempts < 3) {
            throw http.ClientException('connection reset');
          }
          return http.Response('ok', 200);
        },
        timeout: const Duration(milliseconds: 100),
        retries: 2,
        backoff: const [0.05, 0.1],
        url: 'https://example.com/transitorio',
      );

      expect(response.statusCode, 200);
      expect(attempts, 3); // 2 fallos + 1 éxito
      // Backoff 0,05 s + 0,1 s entre intentos.
      expect(stopwatch.elapsedMilliseconds, greaterThanOrEqualTo(140));
    });

    test('fallo persistente → NetException tras agotar (y respeta el tiempo)', () async {
      var attempts = 0;
      final stopwatch = Stopwatch()..start();

      await expectLater(
        withRetry<http.Response>(
          () async {
            attempts += 1;
            // Falla a los 40 ms (bajo el timeout de 100 ms): sigue siendo un
            // error de red transitorio, no un timeout.
            await Future<void>.delayed(const Duration(milliseconds: 40));
            throw http.ClientException('connection reset');
          },
          timeout: const Duration(milliseconds: 100),
          retries: 2,
          backoff: const [0.05, 0.05],
          url: 'https://example.com/persistente',
        ),
        throwsA(
          isA<NetException>()
              .having((e) => e.kind, 'kind', NetErrorKind.network)
              .having((e) => e.cause, 'cause', isA<http.ClientException>())
              .having((e) => e.url, 'url', 'https://example.com/persistente'),
        ),
      );

      expect(attempts, 3); // 1 intento + 2 reintentos
      // Tiempo mínimo esperado: 3 intentos × 40 ms + backoff 0,05 + 0,05 s.
      expect(stopwatch.elapsedMilliseconds, greaterThanOrEqualTo(220));
      expect(stopwatch.elapsedMilliseconds, lessThan(3000));
    });

    test('4xx no se reintenta', () async {
      var attempts = 0;

      await expectLater(
        withRetry<http.Response>(
          () async {
            attempts += 1;
            return http.Response('not found', 404);
          },
          timeout: const Duration(milliseconds: 100),
          retries: 3,
          backoff: const [0.05, 0.05, 0.05],
        ),
        throwsA(
          isA<NetException>()
              .having((e) => e.kind, 'kind', NetErrorKind.http)
              .having((e) => e.statusCode, 'statusCode', 404),
        ),
      );

      expect(attempts, 1); // sin reintentos en 4xx
    });

    test('5xx sí se reintenta y acaba en NetException', () async {
      var attempts = 0;

      await expectLater(
        withRetry<http.Response>(
          () async {
            attempts += 1;
            return http.Response('service unavailable', 503);
          },
          timeout: const Duration(milliseconds: 100),
          retries: 2,
          backoff: const [0.05, 0.05],
        ),
        throwsA(
          isA<NetException>()
              .having((e) => e.kind, 'kind', NetErrorKind.http)
              .having((e) => e.statusCode, 'statusCode', 503),
        ),
      );

      expect(attempts, 3); // 1 intento + 2 reintentos en 5xx
    });

    test('timeout por intento → NetException(timeout)', () async {
      var attempts = 0;
      final stopwatch = Stopwatch()..start();

      await expectLater(
        withRetry<http.Response>(
          () async {
            attempts += 1;
            return Completer<http.Response>().future; // nunca completa
          },
          timeout: const Duration(milliseconds: 50),
          retries: 2,
          backoff: const [0.05, 0.05],
        ),
        throwsA(
          isA<NetException>().having((e) => e.kind, 'kind', NetErrorKind.timeout),
        ),
      );

      expect(attempts, 3); // cada intento se cortó a los 50 ms
      // 3 × 50 ms de timeout + backoff 100 ms → ≥ 250 ms.
      expect(stopwatch.elapsedMilliseconds, greaterThanOrEqualTo(250));
      expect(stopwatch.elapsedMilliseconds, lessThan(3000));
    });

    test('errores no transitorios no se reintentan y no se envuelven', () async {
      var attempts = 0;

      await expectLater(
        withRetry<http.Response>(
          () async {
            attempts += 1;
            throw const FormatException('bad payload');
          },
          timeout: const Duration(milliseconds: 100),
          retries: 3,
        ),
        throwsA(isA<FormatException>()),
      );

      expect(attempts, 1);
    });
  });

  group('perfiles Fase R26', () {
    test('imágenes: 10 s × 2 reintentos (backoff 0,5 / 1 s)', () {
      expect(kNetImageTimeout, const Duration(seconds: 10));
      expect(kNetImageRetries, 2);
      expect(kNetImageBackoff, [0.5, 1.0]);
    });

    test('datos: 15 s × 3 reintentos (backoff 0,5 / 1 / 2 s)', () {
      expect(kNetDataTimeout, const Duration(seconds: 15));
      expect(kNetDataRetries, 3);
      expect(kNetDataBackoff, [0.5, 1.0, 2.0]);
    });
  });
}
