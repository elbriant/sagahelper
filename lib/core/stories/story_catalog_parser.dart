import 'dart:convert';

import 'package:sagahelper/models/stories/story_catalog.dart';

/// [0] = `story_review_table.json`, [1] = `story_table.json`.
StoryCatalog parseStoryCatalog(List<String> inputs) {
  if (inputs.length < 2) {
    throw const FormatException('Missing story catalog inputs');
  }

  final Object? rawReview = jsonDecode(inputs[0]);
  final Object? rawTable = jsonDecode(inputs[1]);
  if (rawReview is! Map || rawTable is! Map) {
    throw const FormatException('Invalid story catalog');
  }

  final List<StoryGroup> curated = <StoryGroup>[];
  final Set<String> curatedTxt = <String>{};
  final Map<String, StoryGroup> groupById = <String, StoryGroup>{};
  final Map<String, StoryPart> partById = <String, StoryPart>{};
  final Set<String> usedPartIds = <String>{};

  for (final Object? rawGroup in rawReview.values) {
    if (rawGroup is! Map) continue;
    final String id = _string(rawGroup['id']);
    if (id.isEmpty) continue;
    final Object? rawUnlocks = rawGroup['infoUnlockDatas'];
    if (rawUnlocks is! List) continue;

    final List<StoryPart> parts = <StoryPart>[];
    final Set<String> seenParts = <String>{};
    for (final Object? rawUnlock in rawUnlocks) {
      if (rawUnlock is! Map) continue;
      final String storyTxt =
          _normalizeStoryTxt(_string(rawUnlock['storyTxt']));
      if (storyTxt.isEmpty) continue;
      String partId = _string(rawUnlock['storyId']).isEmpty
          ? storyTxt
          : _string(rawUnlock['storyId']);
      if (!seenParts.add(partId)) continue;
      if (!usedPartIds.add(partId)) {
        partId = '$id:$partId';
        usedPartIds.add(partId);
      }

      final int sortRaw = rawUnlock['storySort'] is num
          ? (rawUnlock['storySort'] as num).toInt()
          : parts.length;
      final StoryPart part = StoryPart(
        id: partId,
        storyTxt: storyTxt,
        groupId: id,
        name: _string(rawUnlock['storyName']).isEmpty
            ? partId
            : _string(rawUnlock['storyName']),
        code: _string(rawUnlock['storyCode']),
        tag: _string(rawUnlock['avgTag']),
        sort: sortRaw,
      );
      parts.add(part);
      partById[partId] = part;
      curatedTxt.add(storyTxt.toLowerCase());
    }

    if (parts.isEmpty) continue;
    parts.sort((StoryPart a, StoryPart b) {
      final int bySort = a.sort.compareTo(b.sort);
      return bySort != 0 ? bySort : a.name.compareTo(b.name);
    });

    final StoryGroup group = StoryGroup(
      id: id,
      title: _string(rawGroup['name']).isEmpty ? id : _string(rawGroup['name']),
      kind: _kindOf(rawGroup),
      startTime: rawGroup['startTime'] is num
          ? (rawGroup['startTime'] as num).toInt()
          : -1,
      parts: List<StoryPart>.unmodifiable(parts),
    );
    curated.add(group);
    groupById[id] = group;
  }

  _sortCurated(curated);

  final Map<String, List<StoryPart>> extrasByFolder =
      <String, List<StoryPart>>{};
  final Map<String, String> folderTitles = <String, String>{};
  final Set<String> seenExtras = <String>{};

  for (final MapEntry<Object?, Object?> entry in rawTable.entries) {
    final String key = entry.key is String ? entry.key! as String : '';
    final String storyTxt = _normalizeStoryTxt(key);
    if (storyTxt.isEmpty) continue;
    if (curatedTxt.contains(storyTxt.toLowerCase())) continue;

    final Object? value = entry.value;
    if (value is Map && value['disabled'] == true) continue;
    if (!seenExtras.add(storyTxt.toLowerCase())) continue;

    final String folderKey = _folderKey(storyTxt);
    final String folderTitle = _folderTitle(folderKey);
    folderTitles[folderKey] = folderTitle;

    String partId = value is Map && _string(value['id']).isNotEmpty
        ? _string(value['id'])
        : storyTxt;
    if (!usedPartIds.add(partId)) {
      partId = 'extra:$storyTxt';
      usedPartIds.add(partId);
    }
    final StoryPart part = StoryPart(
      id: partId,
      storyTxt: storyTxt,
      groupId: folderKey,
      name: storyTxt,
      code: '',
      tag: '',
      sort: 0,
      isExtra: true,
    );
    extrasByFolder.putIfAbsent(folderKey, () => <StoryPart>[]).add(part);
    // `partById` se rellena después de deduplicar por id: un id repetido no
    // debe tapar el fragmento curado.
  }

  final List<StoryFolder> extraFolders = <StoryFolder>[];
  for (final MapEntry<String, List<StoryPart>> entry
      in extrasByFolder.entries) {
    final List<StoryPart> parts = entry.value
      ..sort((StoryPart a, StoryPart b) => a.name.compareTo(b.name));
    for (final StoryPart part in parts) {
      partById[part.id] = part;
    }
    extraFolders.add(
      StoryFolder(
        key: entry.key,
        title: folderTitles[entry.key] ?? entry.key,
        parts: List<StoryPart>.unmodifiable(parts),
      ),
    );
  }
  extraFolders
      .sort((StoryFolder a, StoryFolder b) => a.title.compareTo(b.title));

  return StoryCatalog(
    curated: List<StoryGroup>.unmodifiable(curated),
    extraFolders: List<StoryFolder>.unmodifiable(extraFolders),
    partById: Map<String, StoryPart>.unmodifiable(partById),
    groupById: Map<String, StoryGroup>.unmodifiable(groupById),
  );
}

StoryGroupKind _kindOf(Map raw) {
  final String actType = _string(raw['actType']);
  final String entryType = _string(raw['entryType']);
  if (actType == 'MAIN_STORY' || entryType == 'MAINLINE') {
    return StoryGroupKind.mainline;
  }
  if (actType == 'MINI_STORY' || entryType == 'MINI_ACTIVITY') {
    return StoryGroupKind.miniActivity;
  }
  if (actType == 'ACTIVITY_STORY' || entryType == 'ACTIVITY') {
    return StoryGroupKind.activity;
  }
  return StoryGroupKind.operatorRecord;
}

void _sortCurated(List<StoryGroup> groups) {
  groups.sort((StoryGroup a, StoryGroup b) {
    final int byKind = a.kind.index.compareTo(b.kind.index);
    if (byKind != 0) return byKind;
    switch (a.kind) {
      case StoryGroupKind.mainline:
        final int byNumber =
            _mainlineNumber(a.id).compareTo(_mainlineNumber(b.id));
        return byNumber != 0 ? byNumber : a.title.compareTo(b.title);
      case StoryGroupKind.activity:
      case StoryGroupKind.miniActivity:
        final int byTime = b.startTime.compareTo(a.startTime);
        return byTime != 0 ? byTime : a.title.compareTo(b.title);
      case StoryGroupKind.operatorRecord:
      case StoryGroupKind.extra:
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    }
  });
}

int _mainlineNumber(String id) {
  final RegExpMatch? match = RegExp(r'^main_(\d+)$').firstMatch(id);
  if (match == null) return 9999;
  return int.tryParse(match.group(1)!) ?? 9999;
}

String _normalizeStoryTxt(String value) {
  String result = value.trim();
  while (result.startsWith('/')) {
    result = result.substring(1);
  }
  if (result.toLowerCase().endsWith('.txt')) {
    result = result.substring(0, result.length - 4);
  }
  if (result.startsWith('story/')) {
    result = result.substring('story/'.length);
  }
  return result;
}

String _folderKey(String storyTxt) {
  final List<String> parts = storyTxt.split('/');
  if (parts.length <= 1) return 'other';
  final String first = parts.first.toLowerCase();
  final String second = parts.length > 1 ? parts[1].toLowerCase() : '';
  if (first == 'obt') {
    return second.isEmpty ? 'obt' : 'obt/$second';
  }
  if (first == 'activities') {
    return second.isEmpty ? 'activities' : 'activities/$second';
  }
  return first;
}

String _folderTitle(String key) {
  final String last = key.split('/').last;
  return switch (last) {
    'guide' => 'Guides',
    'tutorial' => 'Tutorials',
    'roguelike' => 'Roguelike',
    'roguelikeperm' => 'Roguelike',
    'sandboxperm' => 'Sandbox',
    'legion' => 'Legion',
    'rune' => 'Rune',
    _ => _capitalize(last.replaceAll('_', ' ')),
  };
}

String _capitalize(String value) {
  if (value.isEmpty) return value;
  return value[0].toUpperCase() + value.substring(1);
}

String _string(Object? value) => value is String ? value : '';
