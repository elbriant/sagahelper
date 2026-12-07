import 'package:flutter/material.dart';
import 'package:sagahelper/components/materials/material_cost_list.dart';
import 'package:sagahelper/core/app_sheet.dart';
import 'package:sagahelper/models/materials/material_bag.dart';
import 'package:sagahelper/models/materials/material_step.dart';

/// Abre la hoja con los materiales de una sección de la ficha.
Future<void> showMaterialCostSheet({
  required BuildContext context,
  required String title,
  required MaterialBag bag,
  List<MaterialStep>? steps,
  bool defaultByStep = true,
  bool accountMode = false,
}) {
  return showModalBottomSheet<void>(
    context: context,
    constraints: appSheetConstraints(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    enableDrag: true,
    clipBehavior: Clip.hardEdge,
    isScrollControlled: true,
    builder: (BuildContext context) => MaterialCostSheet(
      title: title,
      bag: bag,
      steps: steps,
      defaultByStep: defaultByStep,
      accountMode: accountMode,
    ),
  );
}

class MaterialCostSheet extends StatelessWidget {
  const MaterialCostSheet({
    super.key,
    required this.title,
    required this.bag,
    this.steps,
    this.defaultByStep = true,
    this.accountMode = false,
  });

  final String title;
  final MaterialBag bag;
  final List<MaterialStep>? steps;
  final bool defaultByStep;
  final bool accountMode;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 24.0),
        child: MaterialCostList(
          title: title,
          bag: bag,
          steps: steps,
          defaultByStep: defaultByStep,
          accountMode: accountMode,
        ),
      ),
    );
  }
}
