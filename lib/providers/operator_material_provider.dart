import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/models/materials/material_baseline.dart';

/// Origen del estado de partida del cálculo de materiales.
///
/// Hoy solo existe la implementación "desde cero". El feature futuro de datos
/// de cuenta añadirá otra que devuelva el progreso guardado del operador.
abstract interface class OperatorBaselineSource {
  MaterialBaseline? baselineFor(String operatorId);
}

/// Implementación por defecto: no hay progreso guardado, se calcula desde cero.
class ZeroBaselineSource implements OperatorBaselineSource {
  const ZeroBaselineSource();

  @override
  MaterialBaseline? baselineFor(String operatorId) => null;
}

final operatorBaselineSourceProvider = Provider<OperatorBaselineSource>(
  (ref) => const ZeroBaselineSource(),
);
