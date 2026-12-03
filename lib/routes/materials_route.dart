import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/components/gamedata_status.dart';
import 'package:sagahelper/components/materials/material_cost_list.dart';
import 'package:sagahelper/components/materials/material_plans_sheet.dart';
import 'package:sagahelper/components/materials/operator_picker_sheet.dart';
import 'package:sagahelper/components/materials/plan_operator_card.dart';
import 'package:sagahelper/components/saga_empty.dart';
import 'package:sagahelper/components/skeleton/grid_skeleton.dart';
import 'package:sagahelper/components/traslucent_ui.dart';
import 'package:sagahelper/core/responsive.dart';
import 'package:sagahelper/models/materials/operator_plan_entry.dart';
import 'package:sagahelper/models/server_state.dart' show DataState;
import 'package:sagahelper/models/operator.dart';
import 'package:sagahelper/providers/config_provider.dart';
import 'package:sagahelper/providers/gamedata_recovery.dart';
import 'package:sagahelper/providers/material_plan_provider.dart';
import 'package:sagahelper/providers/material_totals_provider.dart';
import 'package:sagahelper/providers/operator_list_provider.dart';
import 'package:sagahelper/providers/server_provider.dart';
import 'package:sagahelper/utils/misc.dart';

class MaterialsPage extends ConsumerWidget {
  const MaterialsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final translucent =
        ref.watch(configProvider.select((p) => p.useTranslucentUi));
    final operatorsAsync = ref.watch(operatorListProvider);
    final List<OperatorPlanEntry> plan = ref.watch(materialPlanProvider);
    final MaterialTotals totals = ref.watch(materialTotalsProvider);
    // Mientras se descarga el gamedata los providers fallan: se espera en vez
    // de mostrar un error que se resolverá solo.
    final bool downloading =
        ref.watch(currentServerStateProvider).state == DataState.downloading;

    // La calculadora necesita los operadores: si no hay gamedata, se pide.
    requestGamedataIfMissing(ref, operatorsAsync.error);
    invalidateWhenGamedataSettles(ref);

    void addOperator() {
      final List<Operator> operators =
          operatorsAsync.asData?.value ?? const <Operator>[];
      if (operators.isEmpty) return;
      showOperatorPickerSheet(
        context: context,
        operators: operators,
        onPick: (Operator operator) =>
            ref.read(materialPlanProvider.notifier).addOperator(operator),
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
        title: const Text('Material Calculator'),
        leading: IconButton(
          onPressed: () => goBackOr(context, '/tools'),
          icon: const Icon(Icons.arrow_back),
        ),
        actions: [
          IconButton(
            onPressed: () => showMaterialPlansSheet(
              context: context,
              server: ref.read(configProvider).currentServer,
            ),
            icon: const Icon(Icons.bookmarks_outlined),
            tooltip: 'Saved plans',
          ),
          IconButton(
            onPressed: addOperator,
            icon: const Icon(Icons.person_add_alt_1),
            tooltip: 'Add operator',
          ),
          if (plan.isNotEmpty)
            IconButton(
              onPressed: () => ref.read(materialPlanProvider.notifier).clear(),
              icon: const Icon(Icons.delete_sweep_outlined),
              tooltip: 'Clear plan',
            ),
        ],
      ),
      // Builder: `MediaQuery.paddingOf` dentro del body ya incluye el alto del
      // AppBar; sin él la primera card arrancaba debajo de la barra.
      body: Builder(
        builder: (BuildContext context) => operatorsAsync.when(
          data: (List<Operator> operators) {
            if (plan.isEmpty) {
              return const SagaEmpty(
                  message: 'Add an operator to start planning',);
            }
            return ListView(
              padding: EdgeInsets.fromLTRB(
                context.isCompact ? 8.0 : context.contentGutter,
                MediaQuery.paddingOf(context).top + 8.0,
                context.isCompact ? 8.0 : context.contentGutter,
                MediaQuery.paddingOf(context).bottom + 24.0,
              ),
              children: [
                _TotalsCard(totals: totals, operatorCount: plan.length),
                Padding(
                  padding: const EdgeInsets.fromLTRB(6.0, 18.0, 6.0, 6.0),
                  child: Text(
                    'Operators (${plan.length})',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
                for (final OperatorPlanEntry entry in plan)
                  if (_operatorOf(operators, entry.operatorId)
                      case final Operator operator)
                    PlanOperatorCard(operator: operator, entry: entry),
                const SizedBox(height: 12.0),
              ],
            );
          },
          error: (Object error, StackTrace stack) => GamedataStatusView(
            isDownloading: downloading,
            downloadingMessage: 'Updating gamedata...',
            onRetry: () {
              final Server server =
                  ref.read(currentServerStateProvider).server;
              forgetGamedataRecoveryRequest(server);
              ref.invalidate(operatorListProvider);
              requestGamedataIfMissing(ref, error);
            },
          ),
          // Parseando la lista de operadores ⇒ shimmer con el mismo padding
          // que la lista real (incluido el inset del AppBar translúcido).
          loading: () => ListSkeleton(
            itemCount: 5,
            padding: EdgeInsets.fromLTRB(
              context.isCompact ? 8.0 : context.contentGutter,
              MediaQuery.paddingOf(context).top + 8.0,
              context.isCompact ? 8.0 : context.contentGutter,
              MediaQuery.paddingOf(context).bottom + 24.0,
            ),
          ),
        ),
      ),
    );
  }

  Operator? _operatorOf(List<Operator> operators, String id) {
    for (final Operator operator in operators) {
      if (operator.id == id) return operator;
    }
    return null;
  }
}

/// Tarjeta del total: borde marcado y título grande para que destaque.
class _TotalsCard extends StatelessWidget {
  const _TotalsCard({required this.totals, required this.operatorCount});

  final MaterialTotals totals;
  final int operatorCount;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 4.0),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20.0),
        side: BorderSide(
            color: colors.primary.withValues(alpha: 0.4), width: 1.4,),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16.0, 14.0, 16.0, 16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.calculate_outlined, color: colors.primary),
                const SizedBox(width: 8.0),
                Text(
                  'Total',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 2.0),
            Text(
              '$operatorCount ${operatorCount == 1 ? 'operator' : 'operators'}',
              style: TextStyle(color: colors.onSurfaceVariant, fontSize: 13),
            ),
            const SizedBox(height: 14.0),
            MaterialCostList(bag: totals.bag),
          ],
        ),
      ),
    );
  }
}
