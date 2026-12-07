import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/core/stories/story_cover_parser.dart';
import 'package:sagahelper/models/stories/story_cover.dart';
import 'package:sagahelper/providers/stories/story_raw_provider.dart';

final storyCoverProvider = FutureProvider.family<StoryCover, String>(
  (ref, String partId) async {
    final String raw = await ref.watch(storyRawProvider(partId).future);
    return compute(parseStoryCover, raw);
  },
  retry: storySourceRetry,
);
