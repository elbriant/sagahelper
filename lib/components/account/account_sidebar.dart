import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:sagahelper/components/account/account_mismatch_panel.dart';
import 'package:sagahelper/components/account/account_profile_header.dart';
import 'package:sagahelper/core/account/account_api.dart';
import 'package:sagahelper/core/account/account_routes.dart';
import 'package:sagahelper/core/account/account_supported_servers.dart';
import 'package:sagahelper/models/account/account_server.dart';
import 'package:sagahelper/providers/account/account_provider.dart';
import 'package:sagahelper/providers/config_provider.dart';

class AccountSidebar extends ConsumerStatefulWidget {
  const AccountSidebar({super.key});

  @override
  ConsumerState<AccountSidebar> createState() => _AccountSidebarState();
}

class _AccountSidebarState extends ConsumerState<AccountSidebar> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _codeController = TextEditingController();
  late AccountServer _server;
  Timer? _cooldownTimer;
  int _cooldown = 0;

  @override
  void initState() {
    super.initState();
    final current = ref.read(configProvider).currentServer;
    _server = AccountServer.fromServer(current) ?? AccountServer.en;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(accountProvider.notifier).syncOnce();
      }
    });
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _emailController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _cooldown = kAccountCodeCooldown.inSeconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() => _cooldown--);
      if (_cooldown <= 0) {
        timer.cancel();
        _cooldownTimer = null;
      }
    });
  }

  Future<void> _sendCode() async {
    await ref.read(accountProvider.notifier).sendCode(
          _emailController.text,
          _server,
        );
    if (!mounted) return;
    if (ref.read(accountProvider).errorMessage == null) {
      _startCooldown();
    }
  }

  Future<void> _login() async {
    await ref.read(accountProvider.notifier).login(
          _emailController.text,
          _codeController.text,
          _server,
        );
    if (!mounted) return;
    if (ref.read(accountProvider).session != null) {
      _codeController.clear();
    }
  }

  void _openRoute(String route) {
    final GoRouter router = GoRouter.of(context);
    Navigator.of(context).pop();
    router.push(route);
  }

  Future<void> _openUrl(String url) async {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final AccountState state = ref.watch(accountProvider);
    final bool mismatch = ref.watch(accountMismatchProvider);
    final ColorScheme colors = Theme.of(context).colorScheme;

    final double screenWidth = MediaQuery.sizeOf(context).width;
    final double sidebarWidth =
        (screenWidth * (screenWidth < 700 ? 0.78 : 0.45))
            .clamp(300.0, 560.0)
            .toDouble();
    return Drawer(
      width: sidebarWidth,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(24.0)),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            0,
            0,
            0,
            MediaQuery.viewInsetsOf(context).bottom + 24,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16.0, 14.0, 8.0, 4.0),
                child: Row(
                  children: <Widget>[
                    const Icon(Icons.person_outline),
                    const SizedBox(width: 8.0),
                    const Expanded(
                      child: Text(
                        'Account',
                        style: TextStyle(
                          fontSize: 20.0,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              if (state.session == null)
                _loginForm(colors)
              else ...<Widget>[
                if (state.snapshot != null)
                  AccountProfileHeader(profile: state.snapshot!.profile),
                if (mismatch)
                  AccountMismatchPanel(accountServer: state.session!.server),
                if (!mismatch) ...<Widget>[
                  ListTile(
                    leading: const Icon(Icons.people_outline),
                    title: const Text('My operators'),
                    subtitle: Text(
                      '${state.snapshot?.operatorCount ?? 0} owned',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _openRoute(kAccountRosterRoute),
                  ),
                  ListTile(
                    leading: const Icon(Icons.inventory_2_outlined),
                    title: const Text('Inventory'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _openRoute(kAccountInventoryRoute),
                  ),
                  ListTile(
                    leading: const Icon(Icons.search),
                    title: const Text('Search players'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _openRoute(kAccountPlayersRoute),
                  ),
                ],
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.refresh),
                  title: const Text('Refresh account'),
                  enabled: !mismatch && state.phase != AccountPhase.loadingData,
                  subtitle: state.lastFetch == null
                      ? null
                      : Text('Last updated: ${_formatDate(state.lastFetch!)}'),
                  onTap: () => ref.read(accountProvider.notifier).retry(),
                ),
                ListTile(
                  leading: const Icon(Icons.logout),
                  title: const Text('Log out'),
                  onTap: () {
                    ref.read(accountProvider.notifier).logout();
                    _emailController.clear();
                    _codeController.clear();
                  },
                ),
              ],
              if (state.phase == AccountPhase.loadingData ||
                  state.phase == AccountPhase.loggingIn ||
                  state.phase == AccountPhase.sendingCode)
                const Padding(
                  padding: EdgeInsets.all(16.0),
                  child: LinearProgressIndicator(),
                ),
              if (state.errorMessage != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16.0, 8.0, 16.0, 0),
                  child: Text(
                    state.errorMessage!,
                    style: TextStyle(color: colors.error),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _loginForm(ColorScheme colors) {
    final AccountState state = ref.watch(accountProvider);
    final bool busy = state.phase == AccountPhase.sendingCode ||
        state.phase == AccountPhase.loggingIn;
    return AutofillGroup(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16.0, 8.0, 16.0, 8.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            DropdownButtonFormField<AccountServer>(
              key: ValueKey<AccountServer>(_server),
              initialValue: _server,
              decoration: const InputDecoration(
                labelText: 'Account server',
                border: OutlineInputBorder(),
              ),
              items: kAccountSupportedServers
                  .map(
                    (AccountServer server) => DropdownMenuItem<AccountServer>(
                      value: server,
                      child: Text(server.label),
                    ),
                  )
                  .toList(),
              onChanged: busy
                  ? null
                  : (AccountServer? value) {
                      if (value != null) setState(() => _server = value);
                    },
            ),
            const SizedBox(height: 12.0),
            TextField(
              controller: _emailController,
              enabled: !busy,
              autofillHints: const <String>[AutofillHints.email],
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10.0),
            Row(
              children: <Widget>[
                Expanded(
                  child: FilledButton(
                    onPressed: busy || _cooldown > 0 ? null : _sendCode,
                    child: Text(
                      _cooldown > 0 ? 'Resend in ${_cooldown}s' : 'Send code',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12.0),
            TextField(
              controller: _codeController,
              enabled: !busy,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Email code',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10.0),
            FilledButton(
              onPressed: busy ? null : _login,
              child: const Text('Log in'),
            ),
            const SizedBox(height: 16.0),
            Text(
              'Sign-in is handled by ArkPRTS/arkprtserver, an independent '
              'open-source project. SagaHelper does not operate this service '
              'and is not responsible for how your email, code, or session '
              'token are processed. Your session is stored only on this device.',
              style: TextStyle(color: colors.outline, fontSize: 11.0),
            ),
            const SizedBox(height: 6.0),
            Wrap(
              spacing: 12.0,
              children: <Widget>[
                TextButton(
                  onPressed: () =>
                      _openUrl('https://github.com/ashleney/ArkPRTS'),
                  child: const Text('ArkPRTS'),
                ),
                TextButton(
                  onPressed: () =>
                      _openUrl('https://github.com/ashleney/arkprtserver'),
                  child: const Text('arkprtserver'),
                ),
              ],
            ),
            Text(
              'Only EN, JP and KR accounts are supported.',
              style: TextStyle(color: colors.outline, fontSize: 11.0),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime value) {
    final DateTime local = value.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')} '
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }
}
