import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/components/stories/story_asset_image.dart';
import 'package:sagahelper/models/config/local_data_manager.dart';
import 'package:sagahelper/providers/connectivity_provider.dart';

late Directory _cacheRoot;

Widget _app(List<String> urls) {
  return ProviderScope(
    overrides: [
      effectiveIsConnectedProvider.overrideWithValue(false),
    ],
    child: MaterialApp(
      home: Scaffold(
        body: StoryAssetImage(
          urls: urls,
          cacheName: 'test',
          fallback: const Text('fallback'),
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    _cacheRoot = await Directory.systemTemp.createTemp(
      'sagahelper_story_cache_',
    );
    LocalDataManager.cache = _cacheRoot;
  });

  tearDownAll(() async {
    if (await _cacheRoot.exists()) {
      await _cacheRoot.delete(recursive: true);
    }
  });

  testWidgets('offline without a cached candidate shows the fallback', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const <String>[
        'https://example.invalid/a.png',
      ]),
    );

    expect(find.text('fallback'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
