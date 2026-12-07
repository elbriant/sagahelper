import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/models/account/account_server.dart';
import 'package:sagahelper/providers/account/account_provider.dart';
import 'package:sagahelper/providers/config_provider.dart';

class AccountMismatchPanel extends ConsumerWidget {
  const AccountMismatchPanel({super.key, required this.accountServer});

  final AccountServer accountServer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String current = ref.watch(
      configProvider.select((settings) => settings.currentServer.serverString),
    );
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.fromLTRB(16.0, 8.0, 16.0, 8.0),
      color: colors.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Server mismatch',
              style: TextStyle(
                color: colors.onErrorContainer,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4.0),
            Text(
              'This account is on ${accountServer.label}, but the app is using '
              '$current gamedata. Switch to ${accountServer.label} to view '
              'account data.',
              style: TextStyle(color: colors.onErrorContainer),
            ),
            const SizedBox(height: 8.0),
            Wrap(
              spacing: 8.0,
              runSpacing: 4.0,
              children: <Widget>[
                FilledButton(
                  onPressed: () => ref
                      .read(accountProvider.notifier)
                      .switchToAccountServer(),
                  child: Text('Switch to ${accountServer.label}'),
                ),
                OutlinedButton(
                  onPressed: () => ref.read(accountProvider.notifier).logout(),
                  child: const Text('Log out'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
