import 'package:flutter/material.dart';
import 'package:sagahelper/models/account/account_operator.dart';

class AccountOwnedBadge extends StatelessWidget {
  const AccountOwnedBadge({super.key, required this.progress});

  final AccountOperatorProgress? progress;

  @override
  Widget build(BuildContext context) {
    final AccountOperatorProgress? value = progress;
    final bool owned = value != null;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: owned ? const Color(0xCC1B5E20) : const Color(0xCC424242),
        borderRadius: BorderRadius.circular(6.0),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5.0, vertical: 2.0),
        child: Text(
          owned ? 'E${value.elite} Lv${value.level}' : 'Not owned',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10.0,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
