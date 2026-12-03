import 'package:flutter/widgets.dart';

/// Window size classes from Material 3, decided **only by logical width** so
/// the same breakpoint rules apply on every device class (phone, tablet, PC)
/// without any platform checks.
enum WindowClass {
  /// < 600 dp — phone portrait/landscape.
  compact,

  /// 600–839 dp — tablet portrait / small laptop.
  medium,

  /// ≥ 840 dp — tablet landscape / desktop.
  expanded,
}

/// Single source of truth for the breakpoints.
WindowClass windowClassOf(double width) {
  if (width < 600) return WindowClass.compact;
  if (width < 840) return WindowClass.medium;
  return WindowClass.expanded;
}

/// Ancho máximo cómodo del contenido en ventanas no-compactas (sin gutter —
/// el gutter va fuera). Única fuente para los caps de la ficha de operador y
/// de la lista de operators; compact no lo usa (ramas con su propio padding).
const double kWideContentCap = 1280;

extension ResponsiveContext on BuildContext {
  /// Current logical width. Uses [MediaQuery.sizeOf] so widgets depending on
  /// it rebuild on resize without rebuilding on unrelated MediaQuery changes.
  double get screenWidth => MediaQuery.sizeOf(this).width;

  WindowClass get windowClass => windowClassOf(screenWidth);

  bool get isCompact => windowClass == WindowClass.compact;

  bool get isMedium => windowClass == WindowClass.medium;

  bool get isExpanded => windowClass == WindowClass.expanded;

  /// Horizontal gutter applied beside constrained content on non-compact
  /// windows; compact pages keep their own padding untouched.
  double get contentGutter => isCompact ? 0 : 24;

  /// Horizontal padding that centers a [maxWidth]-wide column of content on
  /// wide windows, 0 on compact. Designed for
  /// `ListView(padding: EdgeInsets.symmetric(horizontal: ...))` so the
  /// scrollbar still spans the full window width.
  double centerInsetFor(double maxWidth) {
    final inset = (screenWidth - maxWidth) / 2;
    return inset > 0 ? inset : 0;
  }

  /// Width-driven column count for grids: `available ~/ minTile`, never below
  /// [min].
  ///
  /// [available] defaults to the window width minus the gutter so callers do
  /// not have to repeat the padding math.
  int gridColumns({required double minTile, double? available, int min = 1}) {
    final double effective = available ?? (screenWidth - 2 * contentGutter);
    final int columns = (effective / minTile).floor();
    return columns < min ? min : columns;
  }

  /// Padding de una página de grid cuyo body vive detrás de un AppBar
  /// translúcido.
  ///
  /// `MediaQuery.padding.top` ya incluye la altura del AppBar cuando el
  /// Scaffold usa `extendBodyBehindAppBar`; no se suma `kToolbarHeight`.
  EdgeInsets get gridPagePadding {
    final bool compact = isCompact;
    return EdgeInsets.fromLTRB(
      compact ? 8.0 : 24.0,
      MediaQuery.paddingOf(this).top + (compact ? 4.0 : 12.0),
      compact ? 8.0 : 24.0,
      MediaQuery.paddingOf(this).bottom + 24.0,
    );
  }

  /// Separación entre tiles de un grid de cards (8 compact, 16 ancho).
  double get gridSpacing => isCompact ? 8.0 : 16.0;
}

/// Ancho mínimo de tile del visor de items.
const double kItemTileMinWidthCompact = 118.0;
const double kItemTileMinWidthWide = 160.0;

double itemTileMinWidth(BuildContext context) =>
    context.isCompact ? kItemTileMinWidthCompact : kItemTileMinWidthWide;
