import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/components/account/account_mismatch_panel.dart';
import 'package:sagahelper/components/account/account_operator_banner.dart';
import 'package:sagahelper/components/saga_busy.dart';
import 'package:sagahelper/components/saga_empty.dart';
import 'package:sagahelper/components/saga_error.dart';
import 'package:sagahelper/core/account/account_module_labels.dart';
import 'package:sagahelper/core/account/account_routes.dart';
import 'package:sagahelper/core/operators/operator_hero_tags.dart';
import 'package:sagahelper/core/operators/operator_resolver.dart';
import 'package:sagahelper/models/account/account_operator.dart';
import 'package:sagahelper/models/operator.dart';
import 'package:sagahelper/pages/operator/skeleton.dart';
import 'package:sagahelper/providers/account/account_bootstrap.dart';
import 'package:sagahelper/providers/account/account_provider.dart';
import 'package:sagahelper/providers/account/account_selectors.dart';
import 'package:sagahelper/providers/cache_provider.dart';
import 'package:sagahelper/providers/gamedata_recovery.dart';
import 'package:sagahelper/providers/image_fetch_registry.dart';
import 'package:sagahelper/providers/operator_info_route_provider.dart';
import 'package:sagahelper/providers/operator_list_provider.dart';
import 'package:sagahelper/providers/operator_material_provider.dart';
import 'package:sagahelper/utils/misc.dart';

class AccountOperatorInfoRoute extends ConsumerStatefulWidget {
  const AccountOperatorInfoRoute({super.key, required this.operatorId});

  final String operatorId;

  @override
  ConsumerState<AccountOperatorInfoRoute> createState() =>
      _AccountOperatorInfoRouteState();
}

class _AccountOperatorInfoRouteState
    extends ConsumerState<AccountOperatorInfoRoute> with GamedataRetryState {
  @override
  Widget build(BuildContext context) {
    final String operatorId = widget.operatorId;
    final AccountState account = ref.watch(accountProvider);
    final bool mismatch = ref.watch(accountMismatchProvider);
    ensureAccountLoaded(ref);
    invalidateWhenGamedataSettles(ref);

    Widget scaffold(Widget body) => Scaffold(
          appBar: AppBar(
            title: Text(operatorId),
            leading: IconButton(
              onPressed: () => goBackOr(context, kAccountRosterRoute),
              icon: const Icon(Icons.arrow_back),
            ),
          ),
          body: body,
        );

    if (account.session == null) {
      return scaffold(
        const SagaEmpty(message: 'Open the account panel from Home to sign in'),
      );
    }
    if (mismatch) {
      return scaffold(
        SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: AccountMismatchPanel(accountServer: account.session!.server),
        ),
      );
    }
    if (account.snapshot == null) {
      return scaffold(
        account.phase == AccountPhase.error
            ? SagaError(
                message: account.errorMessage,
                onRetry: () => ref.read(accountProvider.notifier).retry(),
              )
            : const SagaBusy(message: 'Loading account operator...'),
      );
    }
    if (retryingGamedata) {
      return scaffold(const SagaBusy(message: 'Retrying gamedata...'));
    }

    final operatorsAsync = ref.watch(operatorListProvider);
    return operatorsAsync.when(
      loading: () => scaffold(const SagaBusy()),
      error: (Object error, StackTrace stackTrace) => scaffold(
        SagaError(
          error: error,
          onRetry: () => retryGamedataFromPage(
            ref,
            flow: GamedataFlow.operators,
            error: error,
          ),
        ),
      ),
      data: (List<Operator> operators) {
        final Operator? operator = resolveOperator(operators, operatorId);
        if (operator == null) {
          return scaffold(
            const SagaEmpty(message: 'Operator not found in current gamedata'),
          );
        }
        final AccountOperatorProgress? progress =
            account.snapshot!.operators[operator.id];
        final Object? rawEquipDict = ref.watch(
          cacheProvider.select((c) => c.cachedModInfoTable?['equipDict']),
        );
        final Map<String, dynamic>? equipDict =
            rawEquipDict is Map<String, dynamic> ? rawEquipDict : null;
        final List<String> moduleLabels = progress == null
            ? const <String>[]
            : accountModuleLabels(progress.moduleStages, equipDict);
        final Widget content = ProviderScope(
          overrides: [
            accountModeProvider.overrideWithValue(true),
            accountOperatorProgressProvider.overrideWithValue(progress),
            operatorBaselineSourceProvider.overrideWithValue(
              AccountBaselineSource(account.snapshot),
            ),
            accountInventoryProvider
                .overrideWithValue(account.snapshot!.inventory),
            operatorInfoBackRouteProvider
                .overrideWithValue(kAccountRosterRoute),
          ],
          child: OperatorInfoSkeletonPage(
            operator: operator,
            heroTag: accountOperatorHeroTag(operator.id),
            accountBanner: AccountOperatorBanner(
              progress: progress,
              operator: operator,
              moduleLabels: moduleLabels,
            ),
          ),
        );
        return ImageFetchScopeHost(child: content);
      },
    );
  }
}
