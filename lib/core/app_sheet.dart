import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Fracción máxima de la pantalla que puede ocupar una hoja modal.
const double kSheetMaxHeightFraction = 0.8;

/// Ancho máximo de una hoja modal en ventanas anchas.
const double kSheetMaxWidth = 720.0;

/// Límites comunes de las hojas modales.
///
/// El contenido de cada hoja debe poder hacer scroll dentro de este tope.
BoxConstraints appSheetConstraints(BuildContext context) {
  final Size size = MediaQuery.sizeOf(context);
  return BoxConstraints(
    maxWidth: math.min(size.width, kSheetMaxWidth),
    maxHeight: size.height * kSheetMaxHeightFraction,
  );
}
