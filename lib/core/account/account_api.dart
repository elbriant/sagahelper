import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sagahelper/core/account/account_parser.dart';
import 'package:sagahelper/core/account/account_url.dart';
import 'package:sagahelper/core/net.dart';
import 'package:sagahelper/models/account/account_player.dart';
import 'package:sagahelper/models/account/account_server.dart';
import 'package:sagahelper/models/account/account_session.dart';

const Duration kAccountRequestTimeout = Duration(seconds: 30);
const Duration kAccountDataTimeout = Duration(seconds: 60);
const Duration kAccountCodeCooldown = Duration(seconds: 60);
const int kAccountDataRetries = 1;
const int kAccountSearchRetries = 1;
const List<double> kAccountRetryBackoff = <double>[0.5];
const int kAccountSearchLimit = 100;
const String kAccountSessionExpiredMessage = 'Session expired';

class AccountException implements Exception {
  const AccountException({required this.message});

  final String message;

  @override
  String toString() => message;
}

class AccountAuthException extends AccountException {
  const AccountAuthException.sessionExpired()
      : sessionExpired = true,
        super(message: kAccountSessionExpiredMessage);

  const AccountAuthException(String message)
      : sessionExpired = false,
        super(message: message);

  final bool sessionExpired;
}

class AccountRequestException extends AccountException {
  const AccountRequestException({
    required this.statusCode,
    required super.message,
  });

  final int statusCode;
}

class AccountServerException extends AccountException {
  const AccountServerException({
    required this.statusCode,
    required super.message,
  });

  final int statusCode;
}

class AccountApi {
  AccountApi({required String baseUrl, http.Client? client})
      : baseUrl = _normalizeBaseUrlForApi(baseUrl),
        _client = client ?? http.Client(),
        _ownsClient = client == null;

  final String baseUrl;
  final http.Client _client;
  final bool _ownsClient;

  void close() {
    if (_ownsClient) _client.close();
  }

  Future<void> sendCode({
    required AccountServer server,
    required String email,
  }) async {
    final Uri uri = Uri.parse('$baseUrl/api/login/sendcode').replace(
      queryParameters: <String, String>{
        'server': server.name,
        'email': email,
      },
    );
    final _AccountHttpResponse response = await _get(
      uri,
      timeout: kAccountRequestTimeout,
      retries: 0,
      logUrl: _safeLogUrl(uri),
      sensitive: true,
    );
    _ensureSuccess(
      response,
      fallback: 'Could not send the code. Check the email address.',
    );
  }

  Future<AccountSession> login({
    required AccountServer server,
    required String email,
    required String code,
  }) async {
    final Uri uri = Uri.parse('$baseUrl/api/login').replace(
      queryParameters: <String, String>{
        'server': server.name,
        'email': email,
        'code': code,
      },
    );
    final _AccountHttpResponse response = await _get(
      uri,
      timeout: kAccountRequestTimeout,
      retries: 0,
      logUrl: _safeLogUrl(uri),
      sensitive: true,
    );
    _ensureSuccess(
      response,
      fallback: 'Could not sign in. Check the code and try again.',
    );

    final Object? decoded = _decodeJson(response.body);
    if (decoded is! Map) {
      throw const AccountException(
        message: 'The account server returned an unexpected response.',
      );
    }

    final Object? rawChannelUid =
        decoded['channeluid'] ?? decoded['channelUid'];
    final Object? rawToken = decoded['token'];
    if (rawChannelUid is! String ||
        rawToken is! String ||
        rawChannelUid.trim().isEmpty ||
        rawToken.trim().isEmpty) {
      throw const AccountException(
        message: 'The account server returned an invalid session.',
      );
    }

    return AccountSession(
      server: AccountServer.fromName(decoded['server']) ?? server,
      channelUid: rawChannelUid.trim(),
      token: rawToken.trim(),
      savedAt: DateTime.now().toUtc(),
    );
  }

  /// Devuelve el JSON crudo para parsearlo en un isolate sin re-codificarlo
  /// en el hilo principal.
  Future<String> fetchRawUserJson(AccountSession session) async {
    final Uri uri = Uri.parse('$baseUrl/api/raw/user');
    final _AccountHttpResponse response = await _get(
      uri,
      headers: <String, String>{
        'server': session.server.name,
        'channeluid': session.channelUid,
        'token': session.token,
      },
      timeout: kAccountDataTimeout,
      retries: kAccountDataRetries,
      logUrl: _safeLogUrl(uri),
    );
    _ensureSuccess(response, fallback: 'Could not load the account data.');
    if (!response.body.replaceFirst('\uFEFF', '').trimLeft().startsWith('{')) {
      throw const AccountException(
        message: 'The account server returned an unexpected response.',
      );
    }
    return response.body;
  }

  Future<Map<String, dynamic>> fetchRawUser(AccountSession session) async {
    final String body = await fetchRawUserJson(session);
    final Object? decoded = _decodeJson(body);
    if (decoded is! Map) {
      throw const AccountException(
        message: 'The account server returned an unexpected response.',
      );
    }
    return Map<String, dynamic>.from(decoded);
  }

  Future<List<AccountPlayer>> searchPlayers({
    required AccountServer server,
    required String nickname,
    String nickNumber = '',
  }) async {
    final Uri uri = Uri.parse('$baseUrl/api/raw/search').replace(
      queryParameters: <String, String>{
        'server': server.name,
        'nickname': nickname,
        'nicknumber': nickNumber,
      },
    );
    final _AccountHttpResponse response = await _get(
      uri,
      timeout: kAccountRequestTimeout,
      retries: kAccountSearchRetries,
      logUrl: _safeLogUrl(uri),
    );
    _ensureSuccess(response, fallback: 'Could not search players.');

    return parseAccountPlayerList(
      response.body,
    ).take(kAccountSearchLimit).toList(growable: false);
  }

  Future<_AccountHttpResponse> _get(
    Uri uri, {
    Map<String, String>? headers,
    required Duration timeout,
    required int retries,
    required String logUrl,
    bool sensitive = false,
  }) async {
    Future<_AccountHttpResponse> send() async {
      final http.Response response = await _client.get(uri, headers: headers);
      if (response.statusCode >= 500) {
        throw NetException(
          kind: NetErrorKind.http,
          statusCode: response.statusCode,
          message: 'HTTP ${response.statusCode}',
          url: logUrl,
        );
      }
      return _AccountHttpResponse(
        statusCode: response.statusCode,
        body: utf8.decode(response.bodyBytes, allowMalformed: true),
      );
    }

    try {
      if (retries <= 0) {
        return await netAttempt(send, timeout: timeout, url: logUrl);
      }
      return await withRetry(
        send,
        timeout: timeout,
        retries: retries,
        backoff: kAccountRetryBackoff,
        url: logUrl,
      );
    } on NetException catch (error) {
      if (error.kind == NetErrorKind.http && (error.statusCode ?? 0) >= 500) {
        throw AccountServerException(
          statusCode: error.statusCode!,
          message: 'The account server is unavailable. Try again later.',
        );
      }
      if (sensitive) {
        // En login/sendcode el email y el código viajan en la query: este
        // NetException no debe arrastrar el URI ni el error original a logs.
        throw NetException(
          kind: error.kind,
          statusCode: error.statusCode,
          message: switch (error.kind) {
            NetErrorKind.timeout => 'Account request timed out',
            NetErrorKind.network => 'Account network request failed',
            NetErrorKind.http => 'Account request failed',
          },
          url: logUrl,
        );
      }
      rethrow;
    }
  }

  void _ensureSuccess(
    _AccountHttpResponse response, {
    required String fallback,
  }) {
    final int statusCode = response.statusCode;
    if (statusCode >= 200 && statusCode < 300) return;
    if (statusCode == 403) {
      throw const AccountAuthException.sessionExpired();
    }
    if (statusCode == 400) {
      throw AccountRequestException(
        statusCode: statusCode,
        message: _messageFromBody(response.body) ?? fallback,
      );
    }
    if (statusCode >= 500) {
      throw AccountServerException(
        statusCode: statusCode,
        message: 'The account server is unavailable. Try again later.',
      );
    }
    throw AccountRequestException(statusCode: statusCode, message: fallback);
  }

  Object? _decodeJson(String body) {
    try {
      return jsonDecode(body);
    } catch (_) {
      return null;
    }
  }

  String? _messageFromBody(String body) {
    final Object? decoded = _decodeJson(body);
    if (decoded is! Map) return null;
    final Object? message = decoded['message'];
    if (message is! String || message.trim().isEmpty) return null;
    return message.trim();
  }
}

class _AccountHttpResponse {
  const _AccountHttpResponse({required this.statusCode, required this.body});

  final int statusCode;
  final String body;
}

String _normalizeBaseUrlForApi(String baseUrl) {
  return normalizeAccountBaseUrl(baseUrl).replaceFirst(RegExp(r'/+$'), '');
}

String _safeLogUrl(Uri uri) => uri.toString().split('?').first;
