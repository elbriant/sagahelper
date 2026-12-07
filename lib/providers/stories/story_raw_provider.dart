import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/core/stories/story_path_resolver.dart';
import 'package:sagahelper/models/server_state.dart';
import 'package:sagahelper/models/stories/story_catalog.dart';
import 'package:sagahelper/providers/connectivity_provider.dart';
import 'package:sagahelper/providers/provider_retry.dart';
import 'package:sagahelper/providers/server_provider.dart';
import 'package:sagahelper/providers/stories/story_catalog_provider.dart';

final storyRawProvider = FutureProvider.family<String, String>(
  (ref, String partId) async {
    final StoryCatalog catalog = await ref.watch(storyCatalogProvider.future);
    final StoryPart? part = catalog.partById[partId];
    if (part == null) throw StoryUnavailableException(partId);

    final Server server = ref.watch(
      currentServerStateProvider.select((ServerState state) => state.server),
    );
    final ServerNotifier notifier = ref.read(serverProvider(server).notifier);
    final List<String> candidates = storyFileCandidates(part.storyTxt);
    if (candidates.isEmpty) throw StoryUnavailableException(part.storyTxt);

    String? resolved;
    for (final String candidate in candidates) {
      if (await notifier.existFiles(<String>[candidate])) {
        resolved = candidate;
        break;
      }
    }

    resolved ??= await _downloadCandidate(notifier, candidates);
    if (resolved == null) {
      if (!ref.read(effectiveIsConnectedProvider)) {
        throw StoryUnavailableException(part.storyTxt);
      }
      // Un fallo de red no puede convertirse en "historia inexistente": el
      // reintento del provider recupera las tarjetas que antes quedaban en
      // fallback para siempre.
      throw StoryDownloadException(part.storyTxt);
    }

    return notifier.getFile(resolved);
  },
  retry: storySourceRetry,
);

Duration? storySourceRetry(int retryCount, Object error) {
  if (error is StoryUnavailableException || error is FormatException) {
    return null;
  }
  return dataProviderRetry(retryCount, error);
}

Future<String?> _downloadCandidate(
  ServerNotifier notifier,
  List<String> candidates,
) async {
  for (final String candidate in candidates) {
    final bool ready =
        await notifier.ensureExtraFiles(files: <String>[candidate]);
    if (!ready) continue;
    if (await notifier.existFiles(<String>[candidate])) return candidate;
  }
  return null;
}
