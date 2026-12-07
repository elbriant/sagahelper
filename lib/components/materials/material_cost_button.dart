import 'package:flutter/material.dart';

/// Botón que abre el detalle de materiales de una sección.
class MaterialCostButton extends StatelessWidget {
  const MaterialCostButton({
    super.key,
    required this.onPressed,
    this.label = 'Materials',
  });

  final VoidCallback onPressed;
  final String label;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.inventory_2_outlined, size: 18),
      label: Text(label),
      style: TextButton.styleFrom(
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 8.0),
      ),
    );
  }
}
