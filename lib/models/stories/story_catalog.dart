import 'package:flutter/foundation.dart';

enum StoryGroupKind {
  mainline,
  activity,
  miniActivity,
  operatorRecord,
  extra,
}

@immutable
class StoryPart {
  const StoryPart({
    required this.id,
    required this.storyTxt,
    required this.groupId,
    required this.name,
    required this.code,
    required this.tag,
    required this.sort,
    this.isExtra = false,
  });

  final String id;
  final String storyTxt;
  final String groupId;
  final String name;
  final String code;
  final String tag;
  final int sort;
  final bool isExtra;

  String get subtitle {
    final String codePart = code.isEmpty ? '' : code;
    final String tagPart = tag.isEmpty ? '' : tag;
    if (codePart.isEmpty) return tagPart;
    if (tagPart.isEmpty) return codePart;
    return '$codePart · $tagPart';
  }
}

@immutable
class StoryGroup {
  const StoryGroup({
    required this.id,
    required this.title,
    required this.kind,
    required this.startTime,
    required this.parts,
  });

  final String id;
  final String title;
  final StoryGroupKind kind;
  final int startTime;
  final List<StoryPart> parts;
}

@immutable
class StoryFolder {
  const StoryFolder({
    required this.key,
    required this.title,
    required this.parts,
  });

  final String key;
  final String title;
  final List<StoryPart> parts;
}

@immutable
class StoryCatalog {
  const StoryCatalog({
    required this.curated,
    required this.extraFolders,
    required this.partById,
    required this.groupById,
  });

  final List<StoryGroup> curated;
  final List<StoryFolder> extraFolders;
  final Map<String, StoryPart> partById;
  final Map<String, StoryGroup> groupById;

  Iterable<StoryGroup> groupsOf(StoryGroupKind kind) =>
      curated.where((StoryGroup group) => group.kind == kind);

  int get curatedPartCount => curated.fold(
        0,
        (int total, StoryGroup group) => total + group.parts.length,
      );
  int get extraPartCount => extraFolders.fold(
        0,
        (int total, StoryFolder folder) => total + folder.parts.length,
      );

  static const StoryCatalog empty = StoryCatalog(
    curated: <StoryGroup>[],
    extraFolders: <StoryFolder>[],
    partById: <String, StoryPart>{},
    groupById: <String, StoryGroup>{},
  );
}
