import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/data/game_data_source_io.dart';

void main() {
  late Directory root;
  late GameDataSource source;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('sagahelper_io_');
    source = GameDataSource(
      serverLink: 'https://example.invalid',
      serverLocalPath: root.path,
    );
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  test('a zero-byte file counts as missing', () async {
    final File empty = File('${root.path}/story/empty.txt');
    await empty.create(recursive: true);
    await File('${root.path}/story/full.txt').writeAsString('[name="A"] Hi');

    expect(await source.existFiles(<String>['story/empty.txt']), isFalse);
    expect(await source.existFiles(<String>['story/full.txt']), isTrue);
  });
}
