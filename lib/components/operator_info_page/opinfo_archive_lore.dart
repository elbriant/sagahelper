import 'package:flutter/material.dart';
import 'package:sagahelper/components/dialog_box.dart';
import 'package:sagahelper/core/navigation_service.dart';
import 'package:sagahelper/core/responsive.dart';
import 'package:sagahelper/models/operator.dart';
import 'package:sagahelper/utils/extensions.dart';

class OpinfoArchiveLore extends StatelessWidget {
  const OpinfoArchiveLore(this.operator, {super.key});
  final Operator operator;

  void playOperatorRecord() {
    ScaffoldMessenger.of(NavigationService.navigatorKey.currentContext!)
        .showSnackBar(const SnackBar(content: Text('not implemented yet')));
  }

  @override
  Widget build(BuildContext context) {
    bool hasOperatorRecords = (operator.loreInfo['handbookAvgList'] as List).isNotEmpty;
    List storyTextList = (operator.loreInfo['storyTextAudio'] as List);
    List operatorRecords = (operator.loreInfo['handbookAvgList'] as List);

    final List<Widget> items = List.generate(
        hasOperatorRecords ? storyTextList.length + operatorRecords.length : storyTextList.length,
        (index) {
      if (hasOperatorRecords && index >= storyTextList.length) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 24.0),
          child: InkWellDialogBox(
            title:
                'Operator Record: ${operatorRecords[index - storyTextList.length]['storySetName']}',
            body: ((operatorRecords[index - storyTextList.length]['avgList'] as List).first
                as Map)['storyIntro'],
            inkwellFun: playOperatorRecord,
          ),
        );
      }
      if (operator.opPatched &&
          !(((storyTextList[index]['stories'] as List).first as Map)["patchIdList"] as List)
              .contains(operator.id)) {
        return null;
      }

      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 24.0),
        child: DialogBox(
          title: storyTextList[index]['storyTitle'],
          body: ((storyTextList[index]['stories'] as List).first as Map)['storyText'],
        ),
      );
    }).nullParser();

    // Fase R8 (responsive-ui.md): el File tab deja de estirarse a ancho de
    // ventana — columna centrada con tope 900 en 600..1199 y 2 columnas con
    // tope 1280 (`kWideContentCap`, Fase R22) desde 1200. Compact intacto (paridad P5).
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

    // 2 columnas: reparto alternado (las cards de lore son unidades similares).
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
