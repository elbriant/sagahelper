import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:sagahelper/core/freeze_probe.dart';
import 'package:sagahelper/core/net.dart';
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

  // Sin catch a propósito: si la red agota los reintentos el error llega a
  // `bulletinProvider` como AsyncError; un try/catch que trague el fallo deja
  // el provider en `loading` (spinner eterno en Home). La UI ya trata `error`.
  final response = await withRetry(
    () => http.get(
      Uri.parse(url),
      headers: _defaultHeaders,
    ),
    timeout: kNetDataTimeout,
    retries: kNetDataRetries,
    backoff: kNetDataBackoff,
    url: url,
  );

  if (response.statusCode != 200) return null;

  FreezeProbe.phase('bl:decode');
  final data = json.decode(response.body) as Map<String, dynamic>;
  if (data['status'] != 0) return null;

  return BulletinMeta.fromJson(data);
}

Future<Bulletin?> fetchBulletinDetail(String cid, Server server) async {
  final baseUrl = _bulletinDetailBaseUrls[server];
  if (baseUrl == null) return null;

  try {
    // El catch degrada a "detalle vacío" sin tumbar los bulletins que sí
    // cargan.
    final response = await withRetry(
      () => http.get(
        Uri.parse('$baseUrl/$cid'),
        headers: _defaultHeaders,
      ),
      timeout: kNetDataTimeout,
      retries: kNetDataRetries,
      backoff: kNetDataBackoff,
      url: '$baseUrl/$cid',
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
  FreezeProbe.phase('bl:enter');
  final hasConnection = ref.watch(effectiveIsConnectedProvider);
  if (!hasConnection) return null;

  final currentServer = ref.watch(configProvider.select((p) => p.currentServer));

  FreezeProbe.phase('bl:fetch');
  final meta = await fetchBulletinList(currentServer);
  if (meta == null) return null;

  FreezeProbe.phase('bl:enrich');
  final enriched = await _enrichBulletins(meta.list, currentServer);
  FreezeProbe.phase('bl:done');

  return BulletinMeta(
    list: enriched,
    popupList: meta.popupList,
    defaultPopup: meta.defaultPopup,
  );
});
