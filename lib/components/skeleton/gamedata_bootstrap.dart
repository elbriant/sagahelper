import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/core/freeze_probe.dart';
import 'package:sagahelper/providers/connectivity_provider.dart';
import 'package:sagahelper/providers/server_provider.dart';

/// Arranque en frío: en web la caché de gamedata es solo memoria, así que tras
/// una recarga los providers fallan con `'Update gamedata'`. Con deep linking
/// se puede entrar por cualquier URL (ficha, recruitment, extra…), así que este
/// widget comprueba —una vez resuelta la sonda de conectividad, porque mientras
/// reporta "sin conexión" `downloadLastest` abortaría y dejaría el estado en
/// `error`— si faltan archivos y hay conexión, y lanza la misma descarga que
/// hace Home. `downloadLastest` es idempotente por si Home o la ruta detail la
/// piden a la vez.
class GamedataBootstrap extends ConsumerStatefulWidget {
  const GamedataBootstrap({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  ConsumerState<GamedataBootstrap> createState() => _GamedataBootstrapState();
}

class _GamedataBootstrapState extends ConsumerState<GamedataBootstrap> {
  bool _scheduled = false;

  @override
  Widget build(BuildContext context) {
    final connectivity = ref.watch(connectivityProvider);
    connectivity.whenData((_) {
      if (!_scheduled) {
        _scheduled = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _check();
        });
      }
    });
    return widget.child;
  }

  Future<void> _check() async {
    if (!mounted) return;
    if (!ref.read(effectiveIsConnectedProvider)) return;
    final notifier = ref.read(currentServerNotifierProvider);
    FreezeProbe.phase('boot:exist');
    final hasFiles = await notifier.existFiles();
    if (!mounted || hasFiles) return;
    await notifier.downloadLastest();
  }
}
