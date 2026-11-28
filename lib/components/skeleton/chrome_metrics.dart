import 'package:flutter/animation.dart';

/// Métricas y animación compartidas por el "chrome" global de la app
/// (banners de tareas/offline y el inset superior del contenido).
///
/// Banner y contenido deben animarse con **la misma** duración y curva; si uno
/// va por su cuenta, el layout salta a mitad de la transición.
const Duration kBannerAnimationDuration = Duration(milliseconds: 600);
const Curve kBannerAnimationCurve = Curves.ease;

/// Altura de la fila del banner por encima del inset del sistema (notch).
const double kBannerRowHeight = 24.0;
