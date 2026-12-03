import 'package:flutter/foundation.dart';
import 'package:sagahelper/models/materials/material_bag.dart';

/// Un paso del cálculo de materiales (una promoción, una fase de niveles, un
/// nivel de skill o una etapa de módulo) con su coste.
@immutable
class MaterialStep {
  const MaterialStep({required this.label, required this.bag});

  final String label;
  final MaterialBag bag;
}
