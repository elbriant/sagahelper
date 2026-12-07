import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/core/stories/story_path_resolver.dart';
import 'package:sagahelper/core/stories/story_script_parser.dart';
import 'package:sagahelper/models/stories/story_script.dart';
import 'package:sagahelper/providers/stories/story_raw_provider.dart';

final storyScriptProvider = FutureProvider.family<StoryScript, String>(
  (ref, String partId) async {
    final String raw = await ref.watch(storyRawProvider(partId).future);
    final StoryScript script = await compute(parseStoryScript, raw);
    if (script.lines.isEmpty) {
      throw StoryUnavailableException(partId);
    }
    return script;
  },
  retry: storySourceRetry,
);
