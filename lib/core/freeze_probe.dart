import 'dart:async';

import 'package:flutter/foundation.dart';

/// Sonda de diagnóstico de bloqueos del hilo principal, con dos mecanismos
/// complementarios:
///
/// * [phase] registra transiciones de fase con el tiempo transcurrido desde
///   la anterior (`[freeze] +Xms phase: a → b`),
/// * un heartbeat de 500 ms detecta bloqueos reales: un `Timer` sólo puede
///   dispararse cuando el hilo está libre, así que un gap grande significa que
///   el hilo estuvo bloqueado durante ese tiempo
///   (`[freeze] BLOCK Xms phase=<fase vigente>`).
///
/// Todo guardado por `const bool.fromEnvironment('freezeDebug')`: sin
/// `--dart-define=freezeDebug=true` `_enabled` es `false` constante y el
/// compilador poda por completo el timer y los logs (cero coste en el build
/// normal).
class FreezeProbe {
  FreezeProbe._();

  static const bool _enabled = bool.fromEnvironment('freezeDebug');

  static String _phase = 'start';
  static DateTime _lastPhase = DateTime.fromMillisecondsSinceEpoch(0);
  static DateTime _lastTick = DateTime.fromMillisecondsSinceEpoch(0);
  static Timer? _timer;

  /// Arranca el heartbeat. Llamar una sola vez al inicio de `main`.
  static void start() {
    if (!_enabled) return;
    final now = DateTime.now();
    _lastPhase = now;
    _lastTick = now;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      final t = DateTime.now();
      final gap = t.difference(_lastTick);
      if (gap.inMilliseconds > 900) {
        debugPrint('[freeze] BLOCK ${gap.inMilliseconds}ms phase=$_phase');
      }
      _lastTick = t;
    });
  }

  /// Registra una transición de fase (con delta desde la fase anterior).
  static void phase(String name) {
    if (!_enabled) return;
    final now = DateTime.now();
    debugPrint(
      '[freeze] +${now.difference(_lastPhase).inMilliseconds}ms phase: $_phase → $name',
    );
    _phase = name;
    _lastPhase = now;
  }
}
