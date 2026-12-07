import 'package:flutter/foundation.dart';
import 'package:sagahelper/models/account/account_server.dart';

@immutable
class AccountSession {
  const AccountSession({
    required this.server,
    required this.channelUid,
    required this.token,
    this.savedAt,
  });

  final AccountServer server;
  final String channelUid;
  final String token;
  final DateTime? savedAt;

  bool get isValid => channelUid.trim().isNotEmpty && token.trim().isNotEmpty;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'server': server.name,
      'channelUid': channelUid,
      'token': token,
      'savedAt': savedAt?.toUtc().toIso8601String(),
    };
  }

  static AccountSession? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final AccountServer? server = AccountServer.fromName(raw['server']);
    final Object? channelUid = raw['channelUid'];
    final Object? token = raw['token'];
    if (server == null || channelUid is! String || token is! String) {
      return null;
    }
    if (channelUid.trim().isEmpty || token.trim().isEmpty) return null;

    final Object? savedAt = raw['savedAt'];
    return AccountSession(
      server: server,
      channelUid: channelUid,
      token: token,
      savedAt: savedAt is String ? DateTime.tryParse(savedAt) : null,
    );
  }
}
