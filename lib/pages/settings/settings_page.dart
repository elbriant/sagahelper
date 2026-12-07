import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sagahelper/components/traslucent_ui.dart';
import 'package:sagahelper/core/account/account_url.dart';
import 'package:sagahelper/core/responsive.dart';
import 'package:sagahelper/models/config/config_manager.dart';
import 'package:sagahelper/providers/account/account_provider.dart';
import 'package:sagahelper/providers/config_provider.dart';
import 'package:sagahelper/utils/misc.dart';

class SettingsSettings extends ConsumerStatefulWidget {
  const SettingsSettings({super.key});

  @override
  ConsumerState<SettingsSettings> createState() => _SettingsSettingsState();
}

class _SettingsSettingsState extends ConsumerState<SettingsSettings> {
  late final TextEditingController nicknameTextController;

  @override
  void initState() {
    super.initState();
    final nickname = ref.read(configProvider).nickname;
    nicknameTextController = TextEditingController(
      text: nickname,
    );
  }

  @override
  Widget build(BuildContext context) {
    final translucent =
        ref.watch(configProvider.select((p) => p.useTranslucentUi));
    final gamedataUpdates =
        ref.watch(configProvider.select((p) => p.checkGamedataUpdatesOnStart));
    final appUpdates =
        ref.watch(configProvider.select((p) => p.checkAppUpdatesOnStart));
    final audioDownloadConfirm =
        ref.watch(configProvider.select((p) => p.audioDownloadConfirmation));
    final accountBaseUrl =
        ref.watch(configProvider.select((p) => p.accountBaseUrl));

    Future<void> changeNickname() async {
      final String value = nicknameTextController.text.trim();
      FocusScope.of(context).unfocus();
      await ref
          .read(configProvider.notifier)
          .updateSettings(ConfigKeys.nickname, value);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nickname saved')),
      );
    }

    Future<void> editAccountServer() async {
      final String? value = await showDialog<String>(
        context: context,
        builder: (BuildContext context) =>
            _AccountServerDialog(initialValue: accountBaseUrl),
      );
      if (value == null) return;
      final String normalized = normalizeAccountBaseUrl(value);
      if (normalized == accountBaseUrl) return;
      await ref.read(configProvider.notifier).updateSettings(
            ConfigKeys.accountBaseUrl,
            normalized,
          );
      await ref.read(accountProvider.notifier).logout();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Account signed out because the server changed'),
        ),
      );
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      extendBody: true,
      bottomNavigationBar: const SystemNavBar(),
      appBar: AppBar(
        flexibleSpace: ConditionalTranslucentWidget(
          conditional: translucent,
          child: Container(
            color: translucent ? Colors.transparent : null,
          ),
        ),
        backgroundColor: Theme.of(context)
            .colorScheme
            .surfaceContainer
            .withValues(alpha: translucent ? 0.5 : 1),
        title: const Text('Settings'),
        leading: IconButton(
          onPressed: () => goBackOr(context, '/more'),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      // Padding must be read inside the body: Scaffold inflates paddingOf.top
      // with the AppBar height there. In the build context it is only the system
      // inset, so the first title would sit under the AppBar.
      body: Builder(
        builder: (context) => ListView(
          padding: EdgeInsets.fromLTRB(
            context.centerInsetFor(800),
            MediaQuery.paddingOf(context).top + 8.0,
            context.centerInsetFor(800),
            24.0,
          ),
          children: [
            ListTile(
              title: const Text('Personalization'),
              textColor: Theme.of(context).colorScheme.primary,
            ),
            const ListTile(
              title: Text('Nickname'),
              subtitle: Text(
                'Is used to replace "Doctor" on operator\u2019s dialogs',
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18.0),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: nicknameTextController,
                      inputFormatters: [
                        FilteringTextInputFormatter(
                          RegExp("[a-zA-Z]"),
                          allow: true,
                        ),
                      ],
                      decoration: InputDecoration(
                        suffixIcon: IconButton(
                          onPressed: () {
                            nicknameTextController.clear();
                          },
                          icon: const Icon(
                            Icons.clear,
                          ),
                        ),
                        hintText: 'Doctor',
                        border: const OutlineInputBorder(),
                      ),
                      maxLength: 12,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => changeNickname(),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16.0),
                    child: IconButton(
                      tooltip: 'Save nickname',
                      onPressed: changeNickname,
                      icon: const Icon(Icons.save),
                    ),
                  ),
                ],
              ),
            ),
            ListTile(
              title: const Text('Updates'),
              textColor: Theme.of(context).colorScheme.primary,
            ),
            SwitchListTile(
              subtitle: const Text(
                'Check for gamedata updates on app start',
              ),
              title: const Text('Check Gamedata Updates'),
              value: gamedataUpdates,
              onChanged: (state) =>
                  ref.read(configProvider.notifier).updateSettings(
                        ConfigKeys.checkGamedataUpdatesOnStart,
                        state,
                      ),
            ),
            SwitchListTile(
              subtitle: const Text(
                'Check for app updates on app start',
              ),
              title: const Text('Check App Updates'),
              value: appUpdates,
              onChanged: (state) => ref
                  .read(configProvider.notifier)
                  .updateSettings(ConfigKeys.checkAppUpdatesOnStart, state),
            ),
            ListTile(
              title: const Text('Account'),
              textColor: Theme.of(context).colorScheme.primary,
            ),
            ListTile(
              title: const Text('ArkPRTS server'),
              subtitle: Text(accountBaseUrl),
              trailing: const Icon(Icons.edit_outlined),
              onTap: editAccountServer,
            ),
            ListTile(
              title: const Text('Downloads'),
              textColor: Theme.of(context).colorScheme.primary,
            ),
            SwitchListTile(
              subtitle: const Text(
                'Show confirmation dialog before downloading audio',
              ),
              title: const Text('Audio download confirmation'),
              value: audioDownloadConfirm,
              onChanged: (state) => ref
                  .read(configProvider.notifier)
                  .updateSettings(ConfigKeys.audioDownloadConfirmation, state),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountServerDialog extends StatefulWidget {
  const _AccountServerDialog({required this.initialValue});

  final String initialValue;

  @override
  State<_AccountServerDialog> createState() => _AccountServerDialogState();
}

class _AccountServerDialogState extends State<_AccountServerDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('ArkPRTS server'),
      content: TextField(
        controller: _controller,
        keyboardType: TextInputType.url,
        decoration: const InputDecoration(
          hintText: kArkprtsDefaultBaseUrl,
          helperText: 'Self-hosted servers must allow CORS.',
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
