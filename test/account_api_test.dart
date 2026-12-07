import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sagahelper/core/account/account_api.dart';
import 'package:sagahelper/core/account/account_url.dart';
import 'package:sagahelper/core/net.dart';
import 'package:sagahelper/models/account/account_player.dart';
import 'package:sagahelper/models/account/account_server.dart';
import 'package:sagahelper/models/account/account_session.dart';

const String _fixturesPath = 'test/fixtures/account';

String _readFixture(String name) {
  return File('$_fixturesPath/$name').readAsStringSync();
}

AccountSession _session({AccountServer server = AccountServer.en}) {
  return AccountSession(
    server: server,
    channelUid: 'channel-1',
    token: 'token-1',
  );
}

void main() {
  group('normalizeAccountBaseUrl', () {
    test('removes a trailing slash and keeps an optional path', () {
      expect(
        normalizeAccountBaseUrl(' https://example.test/ '),
        'https://example.test',
      );
      expect(
        normalizeAccountBaseUrl('https://example.test/ark/'),
        'https://example.test/ark',
      );
      final AccountApi api = AccountApi(
        baseUrl: 'https://example.test/ark///',
        client: MockClient((_) async {
          return http.Response('', 200);
        }),
      );
      addTearDown(api.close);
      expect(api.baseUrl, 'https://example.test/ark');
      expect(
        normalizeAccountBaseUrl('http://localhost:8080'),
        'http://localhost:8080',
      );
    });

    test('falls back to the default for empty and non-http URLs', () {
      expect(normalizeAccountBaseUrl('   '), kArkprtsDefaultBaseUrl);
      expect(
        normalizeAccountBaseUrl('ftp://example.test'),
        kArkprtsDefaultBaseUrl,
      );

      final AccountApi api = AccountApi(
        baseUrl: 'not a url',
        client: MockClient((_) async {
          return http.Response('', 200);
        }),
      );
      addTearDown(api.close);
      expect(api.baseUrl, kArkprtsDefaultBaseUrl);
    });
  });

  group('AccountApi', () {
    test('sendCode uses one request and never puts the token in the query',
        () async {
      final List<http.Request> requests = <http.Request>[];
      final AccountApi api = AccountApi(
        baseUrl: 'https://example.test/',
        client: MockClient((http.Request request) async {
          requests.add(request);
          return http.Response('{"email":"doctor@example.test"}', 200);
        }),
      );
      addTearDown(api.close);

      await api.sendCode(
        server: AccountServer.kr,
        email: 'doctor@example.test',
      );

      expect(requests, hasLength(1));
      final http.Request request = requests.single;
      expect(request.method, 'GET');
      expect(request.url.path, '/api/login/sendcode');
      expect(request.url.queryParameters, <String, String>{
        'server': 'kr',
        'email': 'doctor@example.test',
      });
      expect(request.url.queryParameters.containsKey('token'), isFalse);
    });

    test('login maps the response to an AccountSession', () async {
      final List<http.Request> requests = <http.Request>[];
      final AccountApi api = AccountApi(
        baseUrl: 'https://example.test',
        client: MockClient((http.Request request) async {
          requests.add(request);
          return http.Response(
            '{"server":"jp","channeluid":"channel-1","token":"token-1"}',
            200,
          );
        }),
      );
      addTearDown(api.close);

      final AccountSession session = await api.login(
        server: AccountServer.jp,
        email: 'doctor@example.test',
        code: '123456',
      );

      expect(session.server, AccountServer.jp);
      expect(session.channelUid, 'channel-1');
      expect(session.token, 'token-1');
      expect(session.savedAt, isNotNull);
      final http.Request request = requests.single;
      expect(request.url.path, '/api/login');
      expect(request.url.queryParameters, <String, String>{
        'server': 'jp',
        'email': 'doctor@example.test',
        'code': '123456',
      });
      expect(request.url.queryParameters.containsKey('token'), isFalse);
    });

    test('fetchRawUser sends the session in headers and no query', () async {
      final List<http.Request> requests = <http.Request>[];
      final AccountApi api = AccountApi(
        baseUrl: 'https://example.test',
        client: MockClient((http.Request request) async {
          requests.add(request);
          return http.Response('{"status":{"nickName":"Doctor"}}', 200);
        }),
      );
      addTearDown(api.close);

      final Map<String, dynamic> raw = await api.fetchRawUser(_session());

      expect(raw['status'], isA<Map<String, dynamic>>());
      final http.Request request = requests.single;
      expect(request.url.path, '/api/raw/user');
      expect(request.url.query, isEmpty);
      expect(request.headers['server'], 'en');
      expect(request.headers['channeluid'], 'channel-1');
      expect(request.headers['token'], 'token-1');
    });

    test('fetchRawUser retries a 5xx once', () async {
      int attempts = 0;
      final AccountApi api = AccountApi(
        baseUrl: 'https://example.test',
        client: MockClient((http.Request request) async {
          attempts++;
          if (attempts == 1) {
            return http.Response('temporary', 500);
          }
          return http.Response('{"status":{"nickName":"Doctor"}}', 200);
        }),
      );
      addTearDown(api.close);

      final Map<String, dynamic> raw = await api.fetchRawUser(_session());

      expect(raw['status'], isNotNull);
      expect(attempts, 2);
    });

    test('searchPlayers sends nickname fields and parses the list', () async {
      final List<http.Request> requests = <http.Request>[];
      final AccountApi api = AccountApi(
        baseUrl: 'https://example.test',
        client: MockClient((http.Request request) async {
          requests.add(request);
          return http.Response(
            _readFixture('search_sample.json'),
            200,
          );
        }),
      );
      addTearDown(api.close);

      final List<AccountPlayer> players = await api.searchPlayers(
        server: AccountServer.en,
        nickname: 'Doctor',
        nickNumber: '1234',
      );

      expect(players, hasLength(2));
      expect(players.first.nickName, 'Scout');
      expect(players.first.assistCharList, hasLength(2));
      final http.Request request = requests.single;
      expect(request.url.path, '/api/raw/search');
      expect(request.url.queryParameters, <String, String>{
        'server': 'en',
        'nickname': 'Doctor',
        'nicknumber': '1234',
      });
      expect(request.headers['token'], isNull);
      expect(request.url.queryParameters.containsKey('token'), isFalse);
    });

    test('403 becomes an AccountAuthException', () async {
      final AccountApi api = AccountApi(
        baseUrl: 'https://example.test',
        client: MockClient((http.Request request) async {
          return http.Response('{"message":"Forbidden"}', 403);
        }),
      );
      addTearDown(api.close);

      await expectLater(
        api.fetchRawUser(_session()),
        throwsA(
          isA<AccountAuthException>()
              .having(
                (AccountAuthException error) => error.sessionExpired,
                'sessionExpired',
                isTrue,
              )
              .having(
                (AccountAuthException error) => error.message,
                'message',
                kAccountSessionExpiredMessage,
              ),
        ),
      );
    });

    test('400 becomes an AccountRequestException with the server message',
        () async {
      final AccountApi api = AccountApi(
        baseUrl: 'https://example.test',
        client: MockClient((http.Request request) async {
          return http.Response('{"message":"Invalid or expired code"}', 400);
        }),
      );
      addTearDown(api.close);

      await expectLater(
        api.login(
          server: AccountServer.en,
          email: 'doctor@example.test',
          code: '000000',
        ),
        throwsA(
          isA<AccountRequestException>()
              .having(
                (AccountRequestException error) => error.statusCode,
                'statusCode',
                400,
              )
              .having(
                (AccountRequestException error) => error.message,
                'message',
                'Invalid or expired code',
              ),
        ),
      );
    });

    test('5xx becomes an AccountServerException', () async {
      final AccountApi api = AccountApi(
        baseUrl: 'https://example.test',
        client: MockClient((http.Request request) async {
          return http.Response('unavailable', 503);
        }),
      );
      addTearDown(api.close);

      await expectLater(
        api.sendCode(
          server: AccountServer.en,
          email: 'doctor@example.test',
        ),
        throwsA(
          isA<AccountServerException>().having(
            (AccountServerException error) => error.statusCode,
            'statusCode',
            503,
          ),
        ),
      );
    });

    test('login rejects an incomplete session response', () async {
      final AccountApi api = AccountApi(
        baseUrl: 'https://example.test',
        client: MockClient((http.Request request) async {
          return http.Response('{"server":"en","channeluid":"channel-1"}', 200);
        }),
      );
      addTearDown(api.close);

      await expectLater(
        api.login(
          server: AccountServer.en,
          email: 'doctor@example.test',
          code: '123456',
        ),
        throwsA(isA<AccountException>()),
      );
    });

    test('fetchRawUser rejects a non-object response', () async {
      final AccountApi api = AccountApi(
        baseUrl: 'https://example.test',
        client: MockClient((http.Request request) async {
          return http.Response('not json', 200);
        }),
      );
      addTearDown(api.close);

      await expectLater(
        api.fetchRawUser(_session()),
        throwsA(isA<AccountException>()),
      );
    });

    test('network errors on sensitive endpoints do not leak the query',
        () async {
      final AccountApi api = AccountApi(
        baseUrl: 'https://example.test',
        client: MockClient((http.Request request) async {
          throw http.ClientException(
            'failed ${request.url}',
            request.url,
          );
        }),
      );
      addTearDown(api.close);

      try {
        await api.login(
          server: AccountServer.en,
          email: 'doctor@example.test',
          code: '123456',
        );
        fail('login should fail');
      } on NetException catch (error) {
        expect(error.message, isNot(contains('doctor@example.test')));
        expect(error.message, isNot(contains('123456')));
        expect(error.url, 'https://example.test/api/login');
        expect(error.cause, isNull);
      }
    });
  });
}
