import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:sagahelper/providers/server_provider.dart';

enum CacheType {
  /// anything apparently
  images('images'),

  baseSkill('baseicon'),

  moduleIcon('modicon'),

  moduleArt('modart'),

  skillIcon('skillicon'),

  operatorArt('opart'),

  operatorAvatar('opicon'),

  operatorLogo('logo'),

  other('other'),

  enemyImage('enemy'),

  itemIcon('item'),

  storyImage('storyimg');

  final String folderLabel;
  const CacheType(this.folderLabel);
}

class LocalDataManager {
  static late final Directory local;

  static late final Directory cache;

  static late final Directory download;

  static Future<void> init() async {
    if (kIsWeb) {
      // Web: no filesystem. Inert stubs so the `late` fields never throw
      // LateInitializationError; every real IO access is branched out by
      // kIsWeb/import-conditional code.
      local = Directory('');
      cache = Directory('');
      download = Directory('');
      return;
    }

    local = await getApplicationDocumentsDirectory();
    cache = await getApplicationCacheDirectory();

    var dirDownloadExists =
        await Directory("/storage/emulated/0/Download/").exists();
    download = dirDownloadExists
        ? Directory("/storage/emulated/0/Download/")
        : Directory("/storage/emulated/0/Downloads/");

    for (var server in Server.values) {
      final dirExist =
          await Directory(p.join(local.path, server.folderLabel)).exists();
      if (!dirExist) {
        await Directory(p.join(local.path, server.folderLabel))
            .create(recursive: true);
      }
    }
    for (var caches in CacheType.values) {
      final dirExist =
          await Directory(p.join(cache.path, caches.folderLabel)).exists();
      if (!dirExist) {
        await Directory(p.join(cache.path, caches.folderLabel))
            .create(recursive: true);
      }
    }
  }

  /// is just local path + server folder lol
  static String localpathServer(Server server) {
    return Directory(p.join(local.path, server.folderLabel)).path;
  }

  /// retrieves File, doesnt guarantees to exist
  static File localCacheFile(String filename, [CacheType? type]) {
    return File(
      p.join(
        cache.path,
        type?.folderLabel ?? CacheType.other.folderLabel,
        filename,
      ),
    );
  }

  static Future<File> localCacheFileExist(
    String filename,
    CacheType? type,
  ) async {
    final file =
        await File(p.join(cache.path, type?.folderLabel ?? 'other', filename))
            .create(
      recursive: true,
    );
    return file;
  }

  static File localCacheFileExistSync(String filename, CacheType? type) {
    final file =
        File(p.join(cache.path, type?.folderLabel ?? 'other', filename))
          ..createSync(
            recursive: true,
          );
    return file;
  }
}
