import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:sagahelper/models/news/operator_news_record.dart';
import 'package:sagahelper/models/news/operator_news_store.dart';
import 'package:sagahelper/providers/operator_news_provider.dart';
import 'package:sagahelper/providers/server_provider.dart' show Server;

class _FailingNewsStore extends OperatorNewsStore {
  @override
  OperatorNewsRecord? read(String serverKey) {
    if (serverKey != 'en') return null;
    return const OperatorNewsRecord(
      version: '1.0',
      knownIds: <String>{'a'},
      newIds: <String>{},
    );
  }

  @override
  Future<void> remove(String serverKey) async {
    throw StateError('Hive failed');
  }
}

void main() {
  group('reconcileOperatorNews', () {
    test('sin registro previo no genera news', () {
      final OperatorNewsRecord? record = reconcileOperatorNews(
        previous: null,
        version: '1.0',
        currentIds: {'a', 'b'},
      );

      expect(record, isNotNull);
      expect(record!.version, '1.0');
      expect(record.knownIds, {'a', 'b'});
      expect(record.newIds, isEmpty);
    });

    test('misma versión deja el registro intacto', () {
      final OperatorNewsRecord previous = const OperatorNewsRecord(
        version: '1.0',
        knownIds: {'a', 'b'},
        newIds: {'b'},
      );

      final OperatorNewsRecord? record = reconcileOperatorNews(
        previous: previous,
        version: '1.0',
        currentIds: {'a', 'b', 'c'},
      );

      expect(identical(record, previous), isTrue);
      expect(record!.newIds, {'b'});
    });

    test('versión nueva marca los ids añadidos', () {
      final OperatorNewsRecord previous = const OperatorNewsRecord(
        version: '1.0',
        knownIds: {'a', 'b'},
        newIds: {},
      );

      final OperatorNewsRecord? record = reconcileOperatorNews(
        previous: previous,
        version: '2.0',
        currentIds: {'a', 'b', 'c', 'd'},
      );

      expect(record!.version, '2.0');
      expect(record.knownIds, {'a', 'b', 'c', 'd'});
      expect(record.newIds, {'c', 'd'});
    });

    test('versión nueva sin altas deja la lista de news vacía', () {
      final OperatorNewsRecord previous = const OperatorNewsRecord(
        version: '1.0',
        knownIds: {'a', 'b'},
        newIds: {},
      );

      final OperatorNewsRecord? record = reconcileOperatorNews(
        previous: previous,
        version: '2.0',
        currentIds: {'a', 'b'},
      );

      expect(record!.newIds, isEmpty);
    });

    test('un parseo vacío no borra la base', () {
      final OperatorNewsRecord previous = const OperatorNewsRecord(
        version: '1.0',
        knownIds: {'a', 'b'},
        newIds: {'b'},
      );

      final OperatorNewsRecord? record = reconcileOperatorNews(
        previous: previous,
        version: '2.0',
        currentIds: const {},
      );

      expect(identical(record, previous), isTrue);
      expect(record!.knownIds, {'a', 'b'});
    });

    test('reconstruir la lista en cada versión deja solo los nuevos de la última', () {
      OperatorNewsRecord? record = reconcileOperatorNews(
        previous: null,
        version: '1.0',
        currentIds: {'a'},
      );
      record = reconcileOperatorNews(
        previous: record,
        version: '2.0',
        currentIds: {'a', 'b'},
      );
      record = reconcileOperatorNews(
        previous: record,
        version: '3.0',
        currentIds: {'a', 'b', 'c'},
      );

      expect(record!.version, '3.0');
      expect(record.newIds, {'c'});
    });

    test('sin reconstruir la lista entre versiones los nuevos se acumulan', () {
      final OperatorNewsRecord? first = reconcileOperatorNews(
        previous: null,
        version: '1.0',
        currentIds: {'a'},
      );

      final OperatorNewsRecord? record = reconcileOperatorNews(
        previous: first,
        version: '3.0',
        currentIds: {'a', 'b', 'c'},
      );

      expect(record!.version, '3.0');
      expect(record.newIds, {'b', 'c'});
    });
  });

  group('OperatorNewsRecord.fromJson', () {
    test('lee un registro válido', () {
      final OperatorNewsRecord? record = OperatorNewsRecord.fromJson({
        'version': '1.0',
        'known': ['a', 'b'],
        'news': ['b'],
      });

      expect(record, isNotNull);
      expect(record!.version, '1.0');
      expect(record.knownIds, {'a', 'b'});
      expect(record.newIds, {'b'});
    });

    test('descarta valores corruptos', () {
      expect(OperatorNewsRecord.fromJson(null), isNull);
      expect(OperatorNewsRecord.fromJson('nope'), isNull);
      expect(OperatorNewsRecord.fromJson({'version': 1, 'known': [], 'news': []}), isNull);
      expect(OperatorNewsRecord.fromJson({'version': '1.0', 'known': 'a', 'news': []}), isNull);
      expect(OperatorNewsRecord.fromJson({'version': '1.0', 'known': [], 'news': []}), isNull);
    });

    test('round-trip por JSON', () {
      final OperatorNewsRecord record = const OperatorNewsRecord(
        version: '1.0',
        knownIds: {'a'},
        newIds: {'a'},
      );

      final OperatorNewsRecord? read = OperatorNewsRecord.fromJson(record.toJson());
      expect(read!.version, record.version);
      expect(read.knownIds, record.knownIds);
      expect(read.newIds, record.newIds);
    });
  });

  group('OperatorNewsNotifier.forget', () {
    test('no propaga un fallo de Hive', () async {
      final ProviderContainer container = ProviderContainer(
        overrides: [
          operatorNewsStoreProvider.overrideWithValue(_FailingNewsStore()),
        ],
      );
      addTearDown(container.dispose);

      await container.read(operatorNewsProvider.notifier).forget(Server.en);
      expect(container.read(operatorNewsProvider), isEmpty);
    });
  });

  group('OperatorNewsStore', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = Directory.systemTemp.createTempSync('sagahelper_news_test');
      Hive.init(tempDir.path);
    });

    tearDown(() async {
      await Hive.close();
      tempDir.deleteSync(recursive: true);
    });

    test('guarda y lee por servidor', () async {
      final OperatorNewsStore store = OperatorNewsStore();
      await store.init();

      final OperatorNewsRecord record = const OperatorNewsRecord(
        version: '1.0',
        knownIds: {'a', 'b'},
        newIds: {'b'},
      );
      await store.write('en', record);

      final OperatorNewsRecord? read = store.read('en');
      expect(read, isNotNull);
      expect(read!.version, '1.0');
      expect(read.knownIds, {'a', 'b'});
      expect(read.newIds, {'b'});

      expect(store.read('jp'), isNull);
    });

    test('elimina el registro del servidor', () async {
      final OperatorNewsStore store = OperatorNewsStore();
      await store.init();

      await store.write(
        'en',
        const OperatorNewsRecord(version: '1.0', knownIds: {'a'}, newIds: {}),
      );
      await store.remove('en');

      expect(store.read('en'), isNull);
    });

    test('sin Hive disponible es un no-op', () async {
      final OperatorNewsStore store = OperatorNewsStore();
      expect(store.isAvailable, isFalse);

      expect(store.read('en'), isNull);
      await store.write(
        'en',
        const OperatorNewsRecord(version: '1.0', knownIds: {'a'}, newIds: {}),
      );
      await store.remove('en');
    });
  });
}
