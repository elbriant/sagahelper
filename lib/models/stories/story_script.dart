import 'package:flutter/foundation.dart';

@immutable
class StoryLine {
  const StoryLine({
    required this.speaker,
    required this.text,
    required this.spriteNames,
    required this.background,
    required this.cg,
    required this.focus,
    required this.isNarration,
    required this.isSubtitle,
    required this.choices,
  });

  final String? speaker;
  final String text;
  final List<String> spriteNames;
  final String? background;
  final String? cg;
  final int? focus;
  final bool isNarration;
  final bool isSubtitle;
  final List<String> choices;

  bool get isChoice => choices.isNotEmpty;

  bool get hasVisualScene =>
      background != null || cg != null || spriteNames.isNotEmpty;
}

@immutable
class StoryScript {
  const StoryScript({
    required this.lines,
    required this.headerTitle,
  });

  final List<StoryLine> lines;
  final String? headerTitle;

  static const StoryScript empty = StoryScript(
    lines: <StoryLine>[],
    headerTitle: null,
  );
}
