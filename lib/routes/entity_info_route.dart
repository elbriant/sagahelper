import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sagahelper/components/entities/entity_detail_view.dart';
import 'package:sagahelper/components/saga_error.dart';
import 'package:sagahelper/components/skeleton/grid_skeleton.dart';
import 'package:sagahelper/components/traslucent_ui.dart';
import 'package:sagahelper/models/entities/catalog_entry.dart';
import 'package:sagahelper/providers/config_provider.dart';
import 'package:sagahelper/providers/entity_catalog_provider.dart';
import 'package:sagahelper/providers/gamedata_recovery.dart';
import 'package:sagahelper/providers/image_fetch_registry.dart';
import 'package:sagahelper/providers/operator_list_provider.dart';
import 'package:sagahelper/providers/server_provider.dart';
import 'package:sagahelper/utils/misc.dart';

/// Ruta `/extra/entities/:id`: detalle de una entidad.
///
/// Si el id no está en el catálogo visible (filtros), se resuelve sin filtros;
/// si no existe, se vuelve a la lista (post-frame, sin bucle: al navegar el
/// widget se desmonta).
class EntityInfoRoute extends ConsumerWidget {
  const EntityInfoRoute({super.key, required this.entityId});

  final String entityId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final translucent = ref.watch(configProvider.select((p) => p.useTranslucentUi));
    final catalogAsync = ref.watch(entityCatalogProvider);

    final Widget body = catalogAsync.when(
      data: (List<CatalogEntry> entries) {
        for (final CatalogEntry candidate in entries) {
          if (candidate.id == entityId) return EntityDetailView(entry: candidate);
        }
        return _EntityById(entityId: entityId);
      },
      error: (Object error, StackTrace stack) => SagaError(
        error: error,
        onRetry: () => _reloadEntityData(ref, error),
      ),
      loading: () => const _EntityLoading(),
    );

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
        backgroundColor:
            Theme.of(context).colorScheme.surfaceContainer.withValues(alpha: translucent ? 0.5 : 1),
        title: Text(entityId),
        leading: IconButton(
          onPressed: () => goBackOr(context, '/extra/entities'),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: ImageFetchScopeHost(child: body),
    );
  }
}

void _reloadEntityData(WidgetRef ref, Object? error, {String? entityId}) {
  final Server server = ref.read(currentServerStateProvider).server;
  forgetGamedataRecoveryRequest(server);
  ref.invalidate(enemyHandbookDownloadProvider);
  ref.invalidate(enemyHandbookProvider);
  ref.invalidate(operatorListProvider);
  ref.invalidate(entityCatalogProvider);
  if (entityId != null) ref.invalidate(entityByIdProvider(entityId));
  requestGamedataIfMissing(ref, error);
}

class _EntityById extends ConsumerWidget {
  const _EntityById({required this.entityId});

  final String entityId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<CatalogEntry?> lookup =
        ref.watch(entityByIdProvider(entityId));

    return lookup.when(
      data: (CatalogEntry? entry) {
        if (entry == null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) context.go('/extra/entities');
          });
          return const _EntityLoading();
        }
        return EntityDetailView(entry: entry);
      },
      error: (Object error, StackTrace stack) => SagaError(
        error: error,
        onRetry: () => _reloadEntityData(ref, error, entityId: entityId),
      ),
      loading: () => const _EntityLoading(),
    );
  }
}

class _EntityLoading extends StatelessWidget {
  const _EntityLoading();

  @override
  Widget build(BuildContext context) {
    final Color surface = Theme.of(context).colorScheme.surfaceContainerHighest;
    return ShimmerSurface(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(12.0),
              ),
            ),
            const SizedBox(height: 14.0),
            Container(
              width: 150,
              height: 18,
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(6.0),
              ),
            ),
            const SizedBox(height: 10.0),
            Container(
              width: 96,
              height: 12,
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(6.0),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
