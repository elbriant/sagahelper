import 'package:flutter/material.dart';
import 'package:sagahelper/components/saga_busy.dart';
import 'package:sagahelper/components/saga_error.dart';

/// Estado de una carga de datos del gamedata.
///
/// Mientras se descarga se muestra el saga de "trabajando"; solo cuando la
/// descarga falla de verdad (sin red, timeout) aparece el error con reintento.
class GamedataStatusView extends StatelessWidget {
  const GamedataStatusView({
    super.key,
    required this.isDownloading,
    this.downloadingMessage = 'Updating gamedata...',
    this.onRetry,
  });

  /// El gamedata se está descargando ahora mismo.
  final bool isDownloading;

  /// Qué se está descargando.
  final String downloadingMessage;

  /// Reintentar la descarga.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    if (isDownloading) {
      return SagaBusy(message: downloadingMessage);
    }
    return SagaError(message: 'Retry again later!', onRetry: onRetry);
  }
}
