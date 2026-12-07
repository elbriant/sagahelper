import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/components/account/account_player_profile_sheet.dart';
import 'package:sagahelper/components/saga_empty.dart';
import 'package:sagahelper/components/skeleton/constrained_content.dart';
import 'package:sagahelper/core/account/account_api.dart';
import 'package:sagahelper/core/account/account_supported_servers.dart';
import 'package:sagahelper/models/account/account_player.dart';
import 'package:sagahelper/models/account/account_server.dart';
import 'package:sagahelper/models/operator.dart';
import 'package:sagahelper/providers/account/account_provider.dart';
import 'package:sagahelper/providers/config_provider.dart';
import 'package:sagahelper/providers/operator_list_provider.dart';
import 'package:sagahelper/utils/misc.dart';

class AccountPlayerSearchPage extends ConsumerStatefulWidget {
  const AccountPlayerSearchPage({super.key});

  @override
  ConsumerState<AccountPlayerSearchPage> createState() =>
      _AccountPlayerSearchPageState();
}

class _AccountPlayerSearchPageState
    extends ConsumerState<AccountPlayerSearchPage> {
  final TextEditingController _nicknameController = TextEditingController();
  final TextEditingController _numberController = TextEditingController();
  late AccountServer _server;
  bool _searching = false;
  String? _error;
  List<AccountPlayer> _results = const <AccountPlayer>[];

  @override
  void initState() {
    super.initState();
    final current = ref.read(configProvider).currentServer;
    _server = AccountServer.fromServer(current) ?? AccountServer.en;
  }

  @override
  void dispose() {
    _nicknameController.dispose();
    _numberController.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final String nickname = _nicknameController.text.trim();
    if (nickname.isEmpty) {
      setState(() => _error = 'Enter a nickname.');
      return;
    }
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final List<AccountPlayer> players =
          await ref.read(accountApiProvider).searchPlayers(
                server: _server,
                nickname: nickname,
                nickNumber: _numberController.text.trim(),
              );
      if (!mounted) return;
      setState(() {
        _results = players;
        _searching = false;
      });
    } on AccountException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _searching = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not search players. Try again later.';
        _searching = false;
      });
    }
  }

  void _openPlayer(AccountPlayer player) {
    final AsyncValue<List<Operator>> operatorsAsync =
        ref.read(operatorListProvider);
    final Map<String, String> names = <String, String>{
      for (final Operator operator
          in operatorsAsync.asData?.value ?? const <Operator>[])
        operator.id: operator.name,
    };
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext context) => AccountPlayerProfileSheet(
        player: player,
        operatorNames: names,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Search players'),
        leading: IconButton(
          onPressed: () => goBackOr(context, '/home'),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: ConstrainedContent(
        maxWidth: 900,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16.0, 12.0, 16.0, 8.0),
              child: Column(
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: _nicknameController,
                          decoration: const InputDecoration(
                            labelText: 'Nickname',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          onSubmitted: (_) => _search(),
                        ),
                      ),
                      const SizedBox(width: 8.0),
                      Expanded(
                        child: TextField(
                          controller: _numberController,
                          decoration: const InputDecoration(
                            labelText: '#',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          keyboardType: TextInputType.number,
                          onSubmitted: (_) => _search(),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8.0),
                  Row(
                    children: <Widget>[
                      DropdownButton<AccountServer>(
                        value: _server,
                        items: kAccountSupportedServers
                            .map(
                              (AccountServer server) =>
                                  DropdownMenuItem<AccountServer>(
                                value: server,
                                child: Text(server.label),
                              ),
                            )
                            .toList(),
                        onChanged: _searching
                            ? null
                            : (AccountServer? value) {
                                if (value != null) {
                                  setState(() => _server = value);
                                }
                              },
                      ),
                      const Spacer(),
                      FilledButton.icon(
                        onPressed: _searching ? null : _search,
                        icon: const Icon(Icons.search),
                        label: const Text('Search'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            if (_searching)
              const LinearProgressIndicator()
            else if (_results.isEmpty)
              const Expanded(
                child: SagaEmpty(message: 'Search by nickname and #number'),
              )
            else
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(8.0, 0, 8.0, 24.0),
                  itemCount: _results.length,
                  itemBuilder: (BuildContext context, int index) {
                    final AccountPlayer player = _results[index];
                    return ListTile(
                      leading: const Icon(Icons.person_outline),
                      title: Text(
                        '${player.nickName}${player.nickNumber.isEmpty ? '' : '#${player.nickNumber}'}',
                      ),
                      subtitle: Text(
                        'Level ${player.level} · ${player.charCnt} operators',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _openPlayer(player),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
