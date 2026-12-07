import 'package:sagahelper/providers/server_provider.dart' show Server;

enum AccountServer {
  en('EN'),
  jp('JP'),
  kr('KR');

  const AccountServer(this.label);

  final String label;

  Server toServer() {
    return switch (this) {
      AccountServer.en => Server.en,
      AccountServer.jp => Server.jp,
      AccountServer.kr => Server.kr,
    };
  }

  static AccountServer? fromServer(Server server) {
    return switch (server) {
      Server.en => AccountServer.en,
      Server.jp => AccountServer.jp,
      Server.kr => AccountServer.kr,
      Server.cn || Server.tw => null,
    };
  }

  static AccountServer? fromName(Object? value) {
    if (value is! String) return null;
    final String normalized = value.trim().toLowerCase();
    for (final AccountServer server in AccountServer.values) {
      if (server.name == normalized) return server;
    }
    return null;
  }
}
