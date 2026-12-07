import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Permite landscape mientras el lector está montado en un teléfono Android/iOS.
/// `main.dart` bloquea portrait en teléfonos; aquí se restaura al salir.
class StoryOrientationScope extends StatefulWidget {
  const StoryOrientationScope({super.key, required this.child});

  final Widget child;

  @override
  State<StoryOrientationScope> createState() => _StoryOrientationScopeState();
}

class _StoryOrientationScopeState extends State<StoryOrientationScope> {
  bool _unlocked = false;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) return;
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    final double shortestSide =
        view.physicalSize.shortestSide / view.devicePixelRatio;
    if (shortestSide >= 600) return;
    _unlocked = true;
    unawaited(
      SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
        DeviceOrientation.portraitUp,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]).catchError((Object _) {}),
    );
  }

  @override
  void dispose() {
    if (_unlocked) {
      unawaited(
        SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
          DeviceOrientation.portraitUp,
        ]).catchError((Object _) {}),
      );
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
