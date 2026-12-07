import 'package:flutter/foundation.dart';
import 'package:sagahelper/models/materials/material_bag.dart';

/// Un paso del cálculo de materiales (una promoción, una fase de niveles, un
/// nivel de skill o una etapa de módulo) con su coste.
@immutable
class MaterialStep {
  const MaterialStep({
    required this.label,
    required this.bag,
    this.completed = false,
  });

  final String label;
  final MaterialBag bag;

  /// El paso ya está cubierto por el estado de cuenta; no hay nada que comprar.
  final bool completed;
}
