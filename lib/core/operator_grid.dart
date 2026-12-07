// Fuente ÚNICA de la lógica de columnas del grid de operators: rangos por
// modo y breakpoint, ancho objetivo de tile en Auto y clamps, para que el
// popup, el grid y la migración de `ConfigManager` no dupliquen fórmulas.

import 'package:flutter/widgets.dart';

import 'package:sagahelper/core/responsive.dart' show kWideContentCap, ResponsiveContext;
import 'package:sagahelper/models/config/types.dart' show OperatorDisplayMode;

/// Alto/ancho de tile del grid de operadores por modo. El roster de cuenta
/// comparte la misma geometría; splash 3:4 es una decisión de producto.
double operatorTileAspectRatio(OperatorDisplayMode mode) {
  return switch (mode) {
    OperatorDisplayMode.portrait => 0.54,
    OperatorDisplayMode.avatar => 1.0,
    OperatorDisplayMode.splash => 3 / 4,
  };
}

/// Rango `[min, max]` de columnas para el modo [mode] según el breakpoint
/// ([compact] = ventana < 600 dp, `context.isCompact`).
(int, int) operatorColumnsRange(OperatorDisplayMode mode, bool compact) {
  if (compact) {
    return switch (mode) {
      OperatorDisplayMode.avatar => (2, 6),
      OperatorDisplayMode.portrait => (2, 6),
      OperatorDisplayMode.splash => (1, 4),
    };
  }
  return switch (mode) {
    OperatorDisplayMode.avatar => (3, 12),
    OperatorDisplayMode.portrait => (2, 10),
    OperatorDisplayMode.splash => (1, 6),
  };
}

/// Ancho objetivo de tile que dispara cada columna extra en Auto: cada
/// `autoTileWidth` px de ancho disponible ⇒ una columna más (redondeado y
/// acotado al rango del modo). Tiles más estrechas en Auto ⇒ más columnas.
double operatorAutoTileWidth(OperatorDisplayMode mode, bool compact) {
  if (compact) {
    return switch (mode) {
      OperatorDisplayMode.avatar => 95,
      OperatorDisplayMode.portrait => 100,
      OperatorDisplayMode.splash => 190,
    };
  }
  return switch (mode) {
    OperatorDisplayMode.avatar => 110,
    OperatorDisplayMode.portrait => 125,
    OperatorDisplayMode.splash => 220,
  };
}

/// Clamp de una preferencia manual al rango vigente del modo/breakpoint.
///
/// El 0 (Auto) y los valores ≤ 0 NO se tocan: el sentinel de Auto vive
/// fuera del dominio de columnas (si se clampara subiría al mínimo y el
/// usuario perdería el Auto sin querer). El filtro de Auto lo hace
/// [effectiveColumns]; este clamp sólo endereza prefs manipuladas a mano
/// (p. ej. 16 tras bajar el techo a 12).
int clampOperatorColumns(OperatorDisplayMode mode, bool compact, int value) {
  if (value <= 0) return 0;
  final (int min, int max) = operatorColumnsRange(mode, compact);
  if (value < min) return min;
  if (value > max) return max;
  return value;
}

/// Columnas en Auto: `availableWidth / autoTileWidth` redondeado y acotado
/// al rango vigente del modo (p. ej. ventana 1440 con grid ≈1330 px ⇒
/// avatar 12, portrait 10, splash 6; móvil 420 ⇒ 4, 4, 2).
int autoOperatorColumns({
  required OperatorDisplayMode mode,
  required bool compact,
  required double availableWidth,
}) {
  final (int min, int max) = operatorColumnsRange(mode, compact);
  final int columns = (availableWidth / operatorAutoTileWidth(mode, compact)).round();
  if (columns < min) return min;
  if (columns > max) return max;
  return columns;
}

/// Columnas efectivas del grid para el modo/breakpoint dados — la fórmula
/// que usan el grid (`operators_route.dart`) y el popup (etiqueta `Auto (N)`):
///
/// - `pref <= 0` (Auto por modo) ⇒ [autoOperatorColumns] con [availableWidth].
/// - `pref > 0` (manual) ⇒ valor del usuario clampado al rango vigente.
int effectiveColumns({
  required OperatorDisplayMode mode,
  required bool compact,
  required double availableWidth,
  required int pref,
}) {
  if (pref <= 0) {
    return autoOperatorColumns(mode: mode, compact: compact, availableWidth: availableWidth);
  }
  return clampOperatorColumns(mode, compact, pref);
}

/// Clamp al rango "unión" (compact ∪ no-compact) del modo: para
/// normalizar prefs LEÍDAS sin contexto de breakpoint (`ConfigManager` no
/// tiene `BuildContext`, así que no sabe qué rango vigente aplicar). Así
/// no se destruye ningún valor válido en ninguno de los dos breakpoints
/// (p. ej. avatar 12 sigue siendo 12); el ajuste fino al breakpoint real
/// lo hace al usar [clampOperatorColumns] / [effectiveColumns].
/// Preserva 0 (Auto).
int normalizeOperatorColumns(OperatorDisplayMode mode, int value) {
  if (value <= 0) return 0;
  final (int minCompact, int maxCompact) = operatorColumnsRange(mode, true);
  final (int minWide, int maxWide) = operatorColumnsRange(mode, false);
  final int min = minCompact < minWide ? minCompact : minWide;
  final int max = maxCompact > maxWide ? maxCompact : maxWide;
  if (value < min) return min;
  if (value > max) return max;
  return value;
}

/// Rango `[min, max]` de columnas del grid de entidades.
(int, int) catalogColumnsRange(bool compact) {
  return compact ? (2, 4) : (2, 6);
}

/// Columnas del grid de entidades: `pref <= 0` (Auto) ⇒ por ancho; si no, el
/// valor del usuario acotado al rango vigente.
///
/// El ancho objetivo de tile es mayor en ventanas anchas: las cards de
/// entidades son cuadradas y en escritorio se ven grandes (≈240 px).
int catalogColumns({
  required bool compact,
  required double availableWidth,
  required int pref,
}) {
  final (int min, int max) = catalogColumnsRange(compact);
  if (pref <= 0) {
    final double tileWidth = compact ? 140.0 : 240.0;
    return (availableWidth / tileWidth).round().clamp(min, max);
  }
  return pref.clamp(min, max);
}

/// Ancho APROXIMADO del grid, sólo para la etiqueta `Auto (N)` del popup:
/// reproduce el layout de `operators_route.dart` con la pantalla
/// (`MediaQuery`) en lugar de los `constraints.maxWidth` reales, que sólo
/// el grid conoce ⇒ la etiqueta es orientativa y el grid manda.
/// Pantalla − gutter del body (8 px/lado en compact, 24 px/lado en
/// no-compact) y, en no-compact, acotado a `kWideContentCap` (1280); sin
/// descontar los 4 px/lado del propio GridView (la aproximación basta).
double approxOperatorGridWidth(BuildContext context) {
  final double width = MediaQuery.sizeOf(context).width;
  final double available = context.isCompact ? width - 16 : width - 48;
  if (available < 0) return 0;
  if (context.isCompact) return available;
  return available > kWideContentCap ? kWideContentCap : available;
}
