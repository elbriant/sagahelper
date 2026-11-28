import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sagahelper/components/skeleton/constrained_content.dart';
import 'package:sagahelper/models/config/config_manager.dart';
import 'package:sagahelper/providers/config_provider.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  @override
  Widget build(BuildContext context) {
    final offlineMode = ref.watch(configProvider.select((p) => p.offlineMode));

    return Scaffold(
      extendBody: true,
      appBar: AppBar(
        title: const Text('More', style: TextStyle(fontSize: 24)),
        elevation: 0,
        centerTitle: true,
      ),
      // El contenido se acota y centra en ventanas anchas.
      body: ConstrainedContent(
        maxWidth: 800,
        child: ListView(
          children: [
            SizedBox(
              height: 200,
              child: DrawerHeader(
                child: Image.asset(
                  'assets/gif/saga_more.gif',
                  fit: BoxFit.fitHeight,
                ),
              ),
            ),
            // Offline mode es app-only: en web no aplica. El separador va con
            // el switch para no quedar huérfano bajo el gif.
            if (!kIsWeb) ...[
              SwitchListTile(
                secondary: const Icon(Icons.wifi_off),
                title: const Text('Offline mode'),
                subtitle: const Text('Disable all network requests'),
                value: offlineMode,
                onChanged: (value) => ref
                    .read(configProvider.notifier)
                    .updateSettings(ConfigKeys.offlineMode, value),
              ),
              const Divider(),
            ],
            ListTile(
              title: const Text('Appearance'),
              leading: const Icon(Icons.color_lens),
              onTap: () => context.push('/more/appearance'),
            ),
            ListTile(
              title: const Text('Server & Data'),
              leading: const Icon(Icons.settings_ethernet),
              onTap: () => context.push('/more/datamanager'),
            ),
            ListTile(
              title: const Text('Language'),
              subtitle: const Text('WIP'),
              leading: const Icon(Icons.language),
              onTap: () {},
            ),
            const Divider(),
            ListTile(
              title: const Text('Settings'),
              leading: const Icon(Icons.settings),
              onTap: () => context.push('/more/settings'),
            ),
            ListTile(
              title: const Text('About'),
              leading: const Icon(Icons.info_outline),
              onTap: () => context.push('/more/about'),
            ),
          ],
        ),
      ),
    );
  }
}
