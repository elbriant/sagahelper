import 'package:flutter/material.dart';
import 'package:sagahelper/models/stories/story_script.dart';

Future<void> showStoryLogSheet({
  required BuildContext context,
  required StoryScript script,
  required int currentIndex,
  required ValueChanged<int> onJump,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (BuildContext context) {
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        minChildSize: 0.35,
        maxChildSize: 0.95,
        builder: (BuildContext context, ScrollController controller) {
          return ListView.builder(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(16.0, 0, 16.0, 24.0),
            itemCount: script.lines.length,
            itemBuilder: (BuildContext context, int index) {
              final StoryLine line = script.lines[index];
              final bool current = index == currentIndex;
              return ListTile(
                dense: true,
                selected: current,
                title: Text(
                  line.speaker ?? (line.isNarration ? 'Narration' : ''),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  line.isChoice ? line.choices.join(' / ') : line.text,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () {
                  onJump(index);
                  Navigator.of(context).pop();
                },
              );
            },
          );
        },
      );
    },
  );
}
