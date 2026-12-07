import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/components/account/account_mismatch_panel.dart';
import 'package:sagahelper/components/account/account_owned_badge.dart';
import 'package:sagahelper/components/operator_info_page/operator_container.dart';
import 'package:sagahelper/components/saga_busy.dart';
import 'package:sagahelper/components/saga_empty.dart';
import 'package:sagahelper/components/saga_error.dart';
import 'package:sagahelper/components/skeleton/constrained_content.dart';
import 'package:sagahelper/core/account/account_routes.dart';
import 'package:sagahelper/core/operator_grid.dart';
import 'package:sagahelper/core/operators/operator_hero_tags.dart';
import 'package:sagahelper/core/responsive.dart';
import 'package:sagahelper/models/account/account_operator.dart';
import 'package:sagahelper/models/operator.dart';
import 'package:sagahelper/providers/account/account_bootstrap.dart';
import 'package:sagahelper/providers/account/account_provider.dart';
import 'package:sagahelper/providers/config_provider.dart';
import 'package:sagahelper/providers/gamedata_recovery.dart';
import 'package:sagahelper/providers/image_fetch_registry.dart';
import 'package:sagahelper/providers/operator_list_provider.dart';
import 'package:sagahelper/utils/misc.dart';

enum _RosterFilter { all, owned, missing }

class AccountRosterPage extends ConsumerStatefulWidget {
  const AccountRosterPage({super.key});

  @override
  ConsumerState<AccountRosterPage> createState() => _AccountRosterPageState();
}

class _AccountRosterPageState extends ConsumerState<AccountRosterPage>
    with GamedataRetryState {
  final TextEditingController _searchController = TextEditingController();
  final Map<int, Object> _tileTokens = <int, Object>{};
  String _search = '';
  _RosterFilter _filter = _RosterFilter.all;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Operator> _filterOperators(
    List<Operator> operators,
    Map<String, AccountOperatorProgress> owned,
  ) {
    final String needle = _search.trim().toLowerCase();
    final List<Operator> result = operators.where((Operator op) {
      final bool isOwned = owned.containsKey(op.id);
      if (_filter == _RosterFilter.owned && !isOwned) return false;
      if (_filter == _RosterFilter.missing && isOwned) return false;
      if (needle.isEmpty) return true;
      return op.names.any(
        (String name) => name.toLowerCase().contains(needle),
      );
    }).toList();
    result.sort((Operator a, Operator b) {
      final int byRarity = b.rarity.compareTo(a.rarity);
      return byRarity != 0
          ? byRarity
          : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final AccountState account = ref.watch(accountProvider);
    final bool mismatch = ref.watch(accountMismatchProvider);
    final AsyncValue<List<Operator>> operatorsAsync =
        ref.watch(operatorListProvider);
    final Map<String, AccountOperatorProgress> owned =
        ref.watch(accountOperatorsProvider);
    ensureAccountLoaded(ref);
    invalidateWhenGamedataSettles(ref);

    final Widget body;
    if (account.session == null) {
      body = const SagaEmpty(
        message: 'Open the account panel from Home to sign in',
      );
    } else if (mismatch) {
      body = SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: AccountMismatchPanel(accountServer: account.session!.server),
      );
    } else if (account.snapshot == null) {
      body = account.phase == AccountPhase.error
          ? SagaError(
              message: account.errorMessage,
              onRetry: () => ref.read(accountProvider.notifier).retry(),
            )
          : const SagaBusy(message: 'Loading account operators...');
    } else if (retryingGamedata) {
      body = const SagaBusy(message: 'Retrying gamedata...');
    } else {
      body = operatorsAsync.when(
        loading: () => const SagaBusy(),
        error: (Object error, StackTrace stackTrace) => SagaError(
          error: error,
          onRetry: () => retryGamedataFromPage(
            ref,
            flow: GamedataFlow.operators,
            error: error,
          ),
        ),
        data: (List<Operator> operators) {
          final Set<String> knownIds =
              operators.map((Operator op) => op.id).toSet();
          final List<String> unknownOwned =
              owned.keys.where((String id) => !knownIds.contains(id)).toList();
          final List<Operator> filtered = _filterOperators(operators, owned);
          return _buildGrid(filtered, owned, unknownOwned);
        },
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Operators'),
        leading: IconButton(
          onPressed: () => goBackOr(context, '/home'),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: ConstrainedContent(maxWidth: 1100, child: body),
    );
  }

  Widget _buildGrid(
    List<Operator> operators,
    Map<String, AccountOperatorProgress> owned,
    List<String> unknownOwned,
  ) {
    final displayMode = ref.watch(
      configProvider.select((settings) => settings.operatorDisplayMode),
    );
    final columnsByMode = ref.watch(
      configProvider.select((settings) => settings.operatorGridColumnsByMode),
    );
    final int ownedCount = owned.length;

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(12.0, 8.0, 12.0, 4.0),
          child: TextField(
            controller: _searchController,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search operator...',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (String value) => setState(() => _search = value),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12.0),
          child: Row(
            children: <Widget>[
              Expanded(
                child: SegmentedButton<_RosterFilter>(
                  segments: const <ButtonSegment<_RosterFilter>>[
                    ButtonSegment<_RosterFilter>(
                      value: _RosterFilter.all,
                      label: Text('All'),
                    ),
                    ButtonSegment<_RosterFilter>(
                      value: _RosterFilter.owned,
                      label: Text('Owned'),
                    ),
                    ButtonSegment<_RosterFilter>(
                      value: _RosterFilter.missing,
                      label: Text('Missing'),
                    ),
                  ],
                  selected: <_RosterFilter>{_filter},
                  onSelectionChanged: (Set<_RosterFilter> value) {
                    setState(() => _filter = value.first);
                  },
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16.0, 8.0, 16.0, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '$ownedCount owned · ${operators.length} shown',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.outline,
                    fontSize: 12.0,
                  ),
                ),
                if (unknownOwned.isNotEmpty)
                  Text(
                    '${unknownOwned.length} account operators not in current gamedata',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 12.0,
                    ),
                  ),
              ],
            ),
          ),
        ),
        Expanded(
          child: operators.isEmpty
              ? const SagaEmpty(message: 'No operators found')
              : ImageFetchScopeHost(
                  child: LayoutBuilder(
                    builder:
                        (BuildContext context, BoxConstraints constraints) {
                      final int columns = effectiveColumns(
                        mode: displayMode,
                        compact: context.isCompact,
                        availableWidth: constraints.maxWidth,
                        pref: columnsByMode[displayMode] ?? 0,
                      );
                      final double aspect =
                          operatorTileAspectRatio(displayMode);
                      return GridView.builder(
                        padding: const EdgeInsets.fromLTRB(4.0, 4.0, 4.0, 24.0),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: columns,
                          childAspectRatio: aspect,
                        ),
                        itemCount: operators.length,
                        itemBuilder: (BuildContext context, int index) {
                          final Operator operator = operators[index];
                          return OperatorContainer(
                            index: index,
                            op: operator,
                            columns: columns,
                            scope: _tileTokens.putIfAbsent(index, Object.new),
                            detailRouteBuilder: accountOperatorRoute,
                            heroTag: accountOperatorHeroTag(operator.id),
                            accountBadge: AccountOwnedBadge(
                              progress: owned[operator.id],
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}
