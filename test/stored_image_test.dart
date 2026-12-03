import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/components/stored_image.dart';
import 'package:sagahelper/models/config/local_data_manager.dart';
import 'package:sagahelper/providers/connectivity_provider.dart';
import 'package:transparent_image/transparent_image.dart';

Widget _offlineImage({
  required bool placeholderOnError,
  Color? placeholderColor,
  String filename = 'missing_avatar.png',
}) {
  return ProviderScope(
    overrides: [
      effectiveIsConnectedProvider.overrideWithValue(false),
    ],
    child: MaterialApp(
      home: StoredCustomImage(
        filename: filename,
        imageUrl: 'https://example.invalid/avatar.png',
        type: CacheType.operatorAvatar,
        placeholder: const AssetImage('assets/placeholders/avatar.png'),
        placeholderColor: placeholderColor,
        placeholderOnError: placeholderOnError,
      ),
    ),
  );
}

void main() {
  setUpAll(() {
    LocalDataManager.cache =
        Directory.systemTemp.createTempSync('sagahelper_cache_');
  });

  tearDownAll(() {
    LocalDataManager.cache.deleteSync(recursive: true);
  });

  testWidgets('offline sin caché no pinta el placeholder si está desactivado', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_offlineImage(placeholderOnError: false));

    final Image image = tester.widget<Image>(find.byType(Image));
    expect(image.image, isA<MemoryImage>());
  });

  testWidgets('offline sin caché conserva el placeholder explícito', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_offlineImage(placeholderOnError: true));

    final Image image = tester.widget<Image>(find.byType(Image));
    expect(image.image, isA<AssetImage>());
    expect(
      (image.image as AssetImage).assetName,
      'assets/placeholders/avatar.png',
    );
  });

  testWidgets('offline aplica placeholderColor al placeholder explícito', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _offlineImage(placeholderOnError: true, placeholderColor: Colors.transparent),
    );

    final Image image = tester.widget<Image>(find.byType(Image));
    expect(image.color, Colors.transparent);
  });

  testWidgets('offline con caché existente usa el archivo local', (
    WidgetTester tester,
  ) async {
    final File cached = LocalDataManager.localCacheFile(
      'cached_avatar.png',
      CacheType.operatorAvatar,
    );
    cached.parent.createSync(recursive: true);
    cached.writeAsBytesSync(kTransparentImage);

    await tester.pumpWidget(
      _offlineImage(
        filename: 'cached_avatar.png',
        placeholderOnError: false,
      ),
    );

    final FadeInImage image =
        tester.widget<FadeInImage>(find.byType(FadeInImage));
    expect(image.image, isA<FileImage>());
    expect(image.placeholder, isA<MemoryImage>());
  });

  testWidgets('offline con caché conserva el placeholder si está activado', (
    WidgetTester tester,
  ) async {
    final File cached = LocalDataManager.localCacheFile(
      'cached_avatar_placeholder.png',
      CacheType.operatorAvatar,
    );
    cached.parent.createSync(recursive: true);
    cached.writeAsBytesSync(kTransparentImage);

    await tester.pumpWidget(
      _offlineImage(
        filename: 'cached_avatar_placeholder.png',
        placeholderOnError: true,
      ),
    );

    final FadeInImage image =
        tester.widget<FadeInImage>(find.byType(FadeInImage));
    expect(image.placeholder, isA<AssetImage>());
  });
}
