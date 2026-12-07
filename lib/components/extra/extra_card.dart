import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:sagahelper/core/responsive.dart';

/// Entrada del hub de Extra: una card que abre una ruta.
///
/// El registro vive en `routes/info_route.dart`; cada feature añade una línea.
class ExtraEntry {
  const ExtraEntry({
    required this.title,
    required this.subtitle,
    required this.route,
    required this.icon,
    required this.backgrounds,
    this.fit = BoxFit.contain,
  });

  final String title;
  final String subtitle;
  final String route;

  /// Icono de la pastilla superior.
  final IconData icon;

  /// Assets locales que rotan como fondo: funcionan sin conexión.
  final List<String> backgrounds;

  /// Ajuste de la capa nítida; `cover` para artes que deben llenar la card.
  final BoxFit fit;
}

/// Card grande del hub: fondo que rota con cross-fade y texto sobre un scrim.
class ExtraCard extends StatefulWidget {
  const ExtraCard({super.key, required this.entry});

  final ExtraEntry entry;

  @override
  State<ExtraCard> createState() => _ExtraCardState();
}

class _ExtraCardState extends State<ExtraCard> {
  static const Duration _interval = Duration(seconds: 6);
  static const Duration _fade = Duration(milliseconds: 900);

  Timer? _timer;
  int _index = 0;
  bool _tickerEnabled = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool enabled = TickerMode.valuesOf(context).enabled;
    if (enabled == _tickerEnabled && _timer != null) return;
    _tickerEnabled = enabled;
    _restartTimer();
  }

  void _restartTimer() {
    _timer?.cancel();
    _timer = null;
    if (!_tickerEnabled || widget.entry.backgrounds.length <= 1) return;
    _timer = Timer.periodic(_interval, (_) {
      if (!mounted) return;
      setState(() => _index = (_index + 1) % widget.entry.backgrounds.length);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<String> backgrounds = widget.entry.backgrounds;
    final ColorScheme colors = Theme.of(context).colorScheme;
    final bool compact = context.isCompact;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20.0),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.6)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20.0),
        clipBehavior: Clip.hardEdge,
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedSwitcher(
              duration: _fade,
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.easeIn,
              // El layout por defecto es un Stack con constraints flojos: la
              // escena se quedaría a su tamaño natural en vez de llenar la card.
              layoutBuilder: (Widget? current, List<Widget> previous) {
                return Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    ...previous,
                    if (current != null) current,
                  ],
                );
              },
              child: _ExtraScene(
                key: ValueKey<int>(_index),
                asset: backgrounds[_index],
                fit: widget.entry.fit,
              ),
            ),
            // Scrim inferior para que el texto se lea sobre cualquier imagen.
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x00000000),
                    Color(0x22000000),
                    Color(0xB3000000),
                  ],
                  stops: [0.0, 0.55, 1.0],
                ),
              ),
            ),
            Positioned(
              top: 12.0,
              left: 12.0,
              child: Container(
                padding: const EdgeInsets.all(8.0),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(14.0),
                  border:
                      Border.all(color: Colors.white.withValues(alpha: 0.16)),
                ),
                child: Icon(widget.entry.icon, size: 20, color: Colors.white),
              ),
            ),
            Positioned(
              left: 16.0,
              right: 16.0,
              bottom: compact ? 12.0 : 18.0,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.entry.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: compact ? 16 : 22,
                      fontWeight: FontWeight.w800,
                      shadows: const [Shadow(blurRadius: 3)],
                    ),
                  ),
                  Text(
                    widget.entry.subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: compact ? 11 : 13,
                      shadows: const [Shadow(blurRadius: 2)],
                    ),
                  ),
                ],
              ),
            ),
            Positioned.fill(
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  splashColor: Colors.white24,
                  highlightColor: Colors.white10,
                  onTap: () => context.push(widget.entry.route),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Escena de fondo: la imagen desenfocada llenando la card y la misma imagen
/// nítida centrada. Así cualquier proporción de imagen queda bien.
class _ExtraScene extends StatelessWidget {
  const _ExtraScene({super.key, required this.asset, required this.fit});

  final String asset;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ImageFiltered(
          imageFilter: ui.ImageFilter.blur(
            sigmaX: 26,
            sigmaY: 26,
            tileMode: TileMode.clamp,
          ),
          child: Image.asset(
            asset,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.low,
          ),
        ),
        const ColoredBox(color: Color(0x59000000)),
        if (fit == BoxFit.cover)
          Image.asset(
            asset,
            fit: BoxFit.cover,
            alignment: Alignment.centerRight,
            filterQuality: FilterQuality.medium,
          )
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(32.0, 32.0, 32.0, 72.0),
            child: Image.asset(
              asset,
              fit: fit,
              filterQuality: FilterQuality.medium,
            ),
          ),
      ],
    );
  }
}
