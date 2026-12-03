import 'package:flutter/material.dart';

/// Estado "en curso": el gamedata (o un archivo extra) se está descargando.
///
/// No es un error: la app sigue trabajando y el usuario ve qué está pasando.
class SagaBusy extends StatelessWidget {
  const SagaBusy({super.key, this.message});

  /// Qué se está haciendo ("Updating gamedata...").
  final String? message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            'assets/gif/saga_loading.gif',
            width: 180,
            fit: BoxFit.contain,
          ),
          if (message != null && message!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w500,
                fontSize: 16,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
