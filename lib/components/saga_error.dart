import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:sagahelper/core/friendly_error.dart';

class SagaError extends StatelessWidget {
  final Object? error;

  /// Sustituye el mensaje que se deduce del error.
  final String? message;

  /// Acción de reintento (normalmente volver a pedir los datos).
  final VoidCallback? onRetry;

  const SagaError({super.key, this.error, this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final String text = message ?? _messageFor(error);

    return Center(
      // Scroll por si el mensaje es largo: el error nunca debe desbordar.
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('assets/gif/saga_err.gif', width: 180),
            const SizedBox(height: 12),
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
                fontWeight: FontWeight.w500,
              ),
              textScaler: const TextScaler.linear(1.10),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
            // Detalle técnico solo en builds de desarrollo.
            if (kDebugMode && error != null) ...[
              const SizedBox(height: 12),
              Text(
                '$error',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.outline,
                  fontSize: 11,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _messageFor(Object? error) {
    if (error == null) return 'Retry again later!';
    if (error is FormatException) return formatExceptionMessage(error);
    return '${friendlyErrorMessage(error)}\nRetry again later!';
  }
}
