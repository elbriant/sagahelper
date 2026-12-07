import 'package:flutter/material.dart';
import 'package:sagahelper/models/stories/story_catalog.dart';

class StoryPartTile extends StatelessWidget {
  const StoryPartTile({
    super.key,
    required this.part,
    required this.onTap,
    this.subtitle,
  });

  final StoryPart part;
  final VoidCallback onTap;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final String line = subtitle ?? part.subtitle;
    return ListTile(
      dense: true,
      leading: const Icon(Icons.menu_book_outlined),
      title: Text(part.name),
      subtitle: line.isEmpty ? null : Text(line),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
