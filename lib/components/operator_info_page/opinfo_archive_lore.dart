import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sagahelper/components/dialog_box.dart';
import 'package:sagahelper/core/responsive.dart';
import 'package:sagahelper/core/stories/story_routes.dart';
import 'package:sagahelper/models/operator.dart';
import 'package:sagahelper/models/stories/story_catalog.dart';
import 'package:sagahelper/providers/stories/story_catalog_provider.dart';

class OpinfoArchiveLore extends ConsumerWidget {
  const OpinfoArchiveLore(this.operator, {super.key});
  final Operator operator;

  Future<void> _openOperatorRecord(
    BuildContext context,
    WidgetRef ref,
    Map<dynamic, dynamic> part,
  ) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      const SnackBar(content: Text('Preparing operator record...')),
    );
    try {
      final StoryCatalog catalog = await ref.read(storyCatalogProvider.future);
      final String storyId =
          part['storyId'] is String ? part['storyId'] as String : '';
      final String storyTxt =
          part['storyTxt'] is String ? part['storyTxt'] as String : '';
      StoryPart? found = catalog.partById[storyId];
      found ??= _findByStoryTxt(catalog, storyTxt);
      if (!context.mounted) return;
      if (found == null) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Operator record is not available')),
        );
        return;
      }
      context.push(storyReaderRoute(found.id));
    } catch (_) {
      if (!context.mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not load the operator record')),
      );
    }
  }

  StoryPart? _findByStoryTxt(StoryCatalog catalog, String storyTxt) {
    final String needle = storyTxt.trim().toLowerCase();
    if (needle.isEmpty) return null;
    for (final StoryPart part in catalog.partById.values) {
      if (part.storyTxt.trim().toLowerCase() == needle) return part;
    }
    return null;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<dynamic> storyTextList =
        operator.loreInfo['storyTextAudio'] as List;
    final List<dynamic> operatorRecords =
        operator.loreInfo['handbookAvgList'] as List;

    final List<Widget> items = <Widget>[];
    for (int index = 0; index < storyTextList.length; index++) {
      if (operator.opPatched &&
          !(((storyTextList[index]['stories'] as List).first
                  as Map)['patchIdList'] as List)
              .contains(operator.id)) {
        continue;
      }
      items.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 24.0),
          child: DialogBox(
            title: storyTextList[index]['storyTitle'],
            body: ((storyTextList[index]['stories'] as List).first
                as Map)['storyText'],
          ),
        ),
      );
    }

    for (final dynamic rawRecord in operatorRecords) {
      if (rawRecord is! Map) continue;
      final Object? rawParts = rawRecord['avgList'];
      if (rawParts is! List) continue;
      final List<Map<dynamic, dynamic>> parts =
          rawParts.whereType<Map<dynamic, dynamic>>().toList();
      for (int index = 0; index < parts.length; index++) {
        final Map<dynamic, dynamic> part = parts[index];
        final String title = rawRecord['storySetName'] is String
            ? rawRecord['storySetName'] as String
            : 'Operator Record';
        final String suffix = parts.length > 1 ? ' ${index + 1}' : '';
        final String intro =
            part['storyIntro'] is String ? part['storyIntro'] as String : '';
        items.add(
          Padding(
            padding:
                const EdgeInsets.symmetric(vertical: 4.0, horizontal: 24.0),
            child: InkWellDialogBox(
              title: 'Operator Record: $title$suffix',
              body: intro.isEmpty ? title : intro,
              inkwellFun: () => _openOperatorRecord(context, ref, part),
            ),
          ),
        );
      }
    }

    final double windowW = MediaQuery.sizeOf(context).width;

    Widget column(List<Widget> children) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        );

    if (windowW < 600) return column(items);
    if (windowW < 1200) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: SizedBox(width: double.maxFinite, child: column(items)),
        ),
      );
    }

    final left = <Widget>[];
    final right = <Widget>[];
    for (var i = 0; i < items.length; i++) {
      (i.isEven ? left : right).add(items[i]);
    }
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: kWideContentCap),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: column(left)),
            const SizedBox(width: 16),
            Expanded(child: column(right)),
          ],
        ),
      ),
    );
  }
}
