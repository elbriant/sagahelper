import 'package:flutter/material.dart';

const Color kNewOperatorBadgeColor = Color(0xFF00E676);

/// Chip "NEW" de los operadores añadidos en la última actualización de gamedata.
class NewOperatorBadge extends StatelessWidget {
  const NewOperatorBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(4.0),
        boxShadow: [
          BoxShadow(
            color: kNewOperatorBadgeColor.withValues(alpha: 0.5),
            blurRadius: 4,
            spreadRadius: 1,
          ),
        ],
      ),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 4.0, vertical: 2.0),
        child: Text(
          'NEW',
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            color: kNewOperatorBadgeColor,
            fontSize: 10,
            fontWeight: FontWeight.w800,
            height: 1,
          ),
        ),
      ),
    );
  }
}
