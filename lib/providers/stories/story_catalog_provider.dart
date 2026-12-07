import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/core/stories/story_catalog_parser.dart';
import 'package:sagahelper/models/server_state.dart';
import 'package:sagahelper/models/stories/story_catalog.dart';
import 'package:sagahelper/providers/connectivity_provider.dart';
import 'package:sagahelper/providers/provider_retry.dart';
import 'package:sagahelper/providers/server_provider.dart';

final List<String> _storyIndexFiles = <String>[
  GameFile.storyReview.path,
  GameFile.storyTable.path,
];

final storyCatalogDownloadProvider = FutureProvider<bool>((ref) async {
  final Server server = ref.watch(
    currentServerStateProvider.select((ServerState state) => state.server),
  );
  final ServerNotifier notifier = ref.read(serverProvider(server).notifier);
  try {
    await ref.read(connectivityProvider.future);
  } catch (_) {
    // Sin sonda se decide con el estado actual.
  }
  return notifier.ensureExtraFiles(files: _storyIndexFiles);
});

final storyCatalogProvider = FutureProvider<StoryCatalog>(
  (ref) async {
    final Server server = ref.watch(
      currentServerStateProvider.select((ServerState state) => state.server),
    );
    // La versión solo fuerza el recálculo cuando el gamedata cambia.
    ref.watch(
      currentServerStateProvider.select((ServerState state) => state.version),
    );
    final ServerNotifier notifier = ref.read(serverProvider(server).notifier);
    final bool ready = await notifier.ensureExtraFiles(files: _storyIndexFiles);
    if (!ready) {
      throw const FormatException('Story catalog is unavailable');
    }

    List<String> raw = <String>[
      await notifier.getFile(GameFile.storyReview.path),
      await notifier.getFile(GameFile.storyTable.path),
    ];
    try {
      return await compute(parseStoryCatalog, raw);
    } on FormatException {
      // Un archivo truncado existe pero no parsea; el retry normal no lo
      // arreglaría porque `ensureExtraFiles` solo comprueba existencia.
      final bool downloaded = await notifier.forceDownloadFiles(
        files: _storyIndexFiles,
      );
      if (!downloaded) rethrow;
      raw = <String>[
        await notifier.getFile(GameFile.storyReview.path),
        await notifier.getFile(GameFile.storyTable.path),
      ];
      return compute(parseStoryCatalog, raw);
    }
  },
  retry: dataProviderRetry,
);
