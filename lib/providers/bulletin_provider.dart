import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:sagahelper/models/bulletin.dart';
import 'package:sagahelper/providers/config_provider.dart';
import 'package:sagahelper/providers/connectivity_provider.dart';
import 'package:sagahelper/providers/server_provider.dart';

const Map<Server, String> _bulletinListUrls = {
  Server.en: 'https://ak-webview.arknights.global/api/game/bulletinList?target=Android',
  Server.jp: 'https://ak-webview.arknights.jp/api/game/bulletinList?target=Android',
  Server.kr: 'https://ak-webview.arknights.kr/api/game/bulletinList?target=Android',
  Server.tw: 'https://ak-webview-tw.gryphline.com/api/game/bulletinList?target=Android',
  Server.cn: 'https://ak-webview.hypergryph.com/api/game/bulletinList?target=Android',
};

const Map<Server, String> _bulletinDetailBaseUrls = {
  Server.en: 'https://ak-webview.arknights.global/api/game/bulletin',
  Server.jp: 'https://ak-webview.arknights.jp/api/game/bulletin',
  Server.kr: 'https://ak-webview.arknights.kr/api/game/bulletin',
  Server.tw: 'https://ak-webview-tw.gryphline.com/api/game/bulletin',
  Server.cn: 'https://ak-webview.hypergryph.com/api/game/bulletin',
};

const Map<String, String> _defaultHeaders = {
  'Content-Type': 'application/json',
  'X-Unity-Version': '2017.4.39f1',
  'User-Agent': 'Dalvik/2.1.0 (Linux; U; Android 11; KB2000 Build/RP1A.201005.001)',
  'Connection': 'Keep-Alive',
};

Future<BulletinMeta?> fetchBulletinList(Server server) async {
  final url = _bulletinListUrls[server];
  if (url == null) return null;

  try {
    final response = await http.get(
      Uri.parse(url),
      headers: _defaultHeaders,
    );

    if (response.statusCode != 200) return null;

    final data = json.decode(response.body) as Map<String, dynamic>;
    if (data['status'] != 0) return null;

    return BulletinMeta.fromJson(data);
  } catch (_) {
    return null;
  }
}

Future<Bulletin?> fetchBulletinDetail(String cid, Server server) async {
  final baseUrl = _bulletinDetailBaseUrls[server];
  if (baseUrl == null) return null;

  try {
    final response = await http.get(
      Uri.parse('$baseUrl/$cid'),
      headers: _defaultHeaders,
    );

    if (response.statusCode != 200) return null;

    final data = json.decode(response.body) as Map<String, dynamic>;
    if (data['status'] != 0) return null;

    final bulletinData = data['data'] as Map<String, dynamic>?;
    if (bulletinData == null) return null;

    return Bulletin.fromJsonDetail(bulletinData);
  } catch (_) {
    return null;
  }
}

Future<List<Bulletin>> _enrichBulletins(
  List<Bulletin> bulletins,
  Server server,
) async {
  final futures = bulletins.map((b) async {
    final detail = await fetchBulletinDetail(b.cid, server);
    if (detail == null) return b;
    return b.copyWith(
      displayType: detail.displayType,
      header: detail.header,
      content: detail.content,
      jumpLink: detail.jumpLink,
      bannerImageUrl: detail.bannerImageUrl,
    );
  });

  return Future.wait(futures);
}

final bulletinProvider = FutureProvider<BulletinMeta?>((ref) async {
  final hasConnection = ref.watch(effectiveIsConnectedProvider);
  if (!hasConnection) return null;

  final currentServer = ref.watch(configProvider.select((p) => p.currentServer));

  final meta = await fetchBulletinList(currentServer);
  if (meta == null) return null;

  final enriched = await _enrichBulletins(meta.list, currentServer);

  return BulletinMeta(
    list: enriched,
    popupList: meta.popupList,
    defaultPopup: meta.defaultPopup,
  );
});
