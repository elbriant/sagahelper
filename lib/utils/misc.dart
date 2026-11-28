import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:sagahelper/components/popup_dialog.dart';
import 'package:sagahelper/core/freeze_probe.dart';
import 'package:sagahelper/core/navigation_service.dart';
import 'package:sagahelper/core/net.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:http/http.dart' as http;

/// Back con deep link: si hay ruta bajo la actual (`context.push`), poppea y
/// restaura la URL; si es la única ruta del root nav (F5 directo sobre una URL
/// detail), `Navigator.pop` dejaría la pantalla en blanco ⇒ vamos a [fallback].
void goBackOr(BuildContext context, String fallback) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(fallback);
  }
}

Future<void> openUrl(
  String urlStr, {
  LaunchMode mode = LaunchMode.externalApplication,
}) async {
  final Uri uri = Uri.parse(urlStr);
  if (await canLaunchUrl(uri)) {
    await launchUrl(uri, mode: mode);
  } else {
    throw Exception('Could not launch $uri');
  }
}

bool isVersionGreaterThan(String newVersion, String currentVersion) {
  List<String> currentV = currentVersion.split(".");
  List<String> newV = newVersion.split(".");
  bool a = false;
  for (var i = 0; i <= 2; i++) {
    a = int.parse(newV[i]) > int.parse(currentV[i]);
    if (int.parse(newV[i]) != int.parse(currentV[i])) break;
  }
  return a;
}

enum UpdateStatus { upToDate, alertSended, failedToFetch }

/// returns [UpdateStatus.alertSended] if statusCode 200 and sended alert
/// returns [UpdateStatus.upToDate] if statusCode 200 but app its up to date
/// else returns [UpdateStatus.failedToFetch]
///
/// [onError] triggered when statusCode != 200
Future<UpdateStatus> fetchUpdateAndAlert({
  void Function(Exception)? onError,
  bool hasConnection = true,
}) async {
  if (!hasConnection) {
    return UpdateStatus.failedToFetch;
  }
  try {
    // Sin timeout el chequeo de updates quedaría pendiente para siempre (el
    // try/catch no cubre futuros que nunca completan); al agotar,
    // NetException → catch → UpdateStatus.failedToFetch.
    final releasesUrl = 'https://api.github.com/repos/elbriant/sagahelper/releases/latest';
    FreezeProbe.phase('upd:get');
    final response = await withRetry(
      () => http.get(Uri.parse(releasesUrl)),
      timeout: kNetDataTimeout,
      retries: kNetDataRetries,
      backoff: kNetDataBackoff,
      url: releasesUrl,
    );
    FreezeProbe.phase('upd:decode');

    if (response.statusCode == 200) {
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      FreezeProbe.phase('upd:info');

      PackageInfo packageInfo = await PackageInfo.fromPlatform();
      String version = packageInfo.version;
      String githubVersion = (json['tag_name'] as String).substring(1);

      if (isVersionGreaterThan(githubVersion, version)) {
        PopupDialog.appUpdateAlert(
          context: NavigationService.navigatorKey.currentContext!,
          label: json["name"],
          body: json["body"],
          updateUrl: json["html_url"],
          currentVersion: version,
          newVersion: githubVersion,
        );
        return UpdateStatus.alertSended;
      } else {
        return UpdateStatus.upToDate;
      }
    }
    throw Exception("Response error, status code: ${response.statusCode}");
  } on Exception catch (e) {
    onError?.call(e);
    return UpdateStatus.failedToFetch;
  }
}
