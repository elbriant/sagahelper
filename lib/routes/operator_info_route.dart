import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sagahelper/components/shimmer.dart';
import 'package:sagahelper/components/shimmer_loading_mask.dart';
import 'package:sagahelper/core/responsive.dart';
import 'package:sagahelper/models/operator.dart';
import 'package:sagahelper/models/server_state.dart';
import 'package:sagahelper/pages/operator/skeleton.dart';
import 'package:sagahelper/providers/connectivity_provider.dart';
import 'package:sagahelper/providers/image_fetch_registry.dart';
import 'package:sagahelper/providers/operator_list_provider.dart';
import 'package:sagahelper/providers/server_provider.dart';

/// Ruta `/operators/:id` (fuera del shell, root navigator). Resuelve el id
/// contra [operatorListProvider] y monta la ficha; mientras carga muestra un
/// shimmer (no se puede construir `OperatorInfoSkeletonPage` sin un `Operator`:
/// requiere `name`/`id`). Id desconocido ⇒ redirect a `/operators` (post-frame,
/// sin bucle: al navegar el widget se desmonta).
///
/// La caché de gamedata de web es solo memoria: en un reload el provider lanza
/// `'Update gamedata'` aunque el flujo de descarga vaya a ir bien, así que se
/// lanza una vez la misma descarga que hace Home y se espera en shimmer.
class OperatorInfoRoute extends ConsumerStatefulWidget {
  const OperatorInfoRoute({
    super.key,
    required this.operatorId,
    this.tab = '',
  });

  /// `char_003_kalts` o alias de `customNames`/nombre (`op.names`).
  final String operatorId;

  /// Query `?tab=art|voice` — default archive.
  final String tab;

  @override
  ConsumerState<OperatorInfoRoute> createState() => _OperatorInfoRouteState();
}

class _OperatorInfoRouteState extends ConsumerState<OperatorInfoRoute> {
  /// El provider se reconstruye con cada cambio de estado del server; la
  /// descarga solo se lanza una vez.
  bool _downloadAttempted = false;

  int get _initialTabIndex {
    switch (widget.tab.toLowerCase()) {
      case 'art':
        return 1;
      case 'voice':
        return 2;
      default:
        return 0;
    }
  }

  /// id exacto, si no nombre/alias case-insensitivo (op.names ya incluye
  /// los alias de customNames).
  Operator? _resolve(List<Operator> operators) {
    for (final op in operators) {
      if (op.id == widget.operatorId) {
        return op;
      }
    }
    final wanted = widget.operatorId.toLowerCase();
    for (final op in operators) {
      for (final name in op.names) {
        if (name.toLowerCase() == wanted) {
          return op;
        }
      }
    }
    return null;
  }

  void _redirectOperators() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.go('/operators');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final operatorsAsync = ref.watch(operatorListProvider);
    final serverState = ref.watch(currentServerStateProvider);

    // Host de scope de ruta: todas las ramas (loading/error/data) quedan dentro
    // del mismo host para que su token no se regenere al resolver el provider.
    // Al desmontar (pop) su alcance se vacía un frame después, para que el grid
    // (vivo debajo) registre antes cualquier URL compartida. Los tabs viven
    // dentro de la ficha y no disparan releases.
    final Widget content = operatorsAsync.when(
      loading: () => _OperatorLoadingShimmer(operatorId: widget.operatorId),
      error: (error, stackTrace) {
        // La descarga previa falló de verdad (p. ej. HTTP 404): al grid, que
        // tiene su UI de error.
        if (_downloadAttempted && serverState.state == DataState.error) {
          _redirectOperators();
          return const _OperatorLoadingShimmer(operatorId: '');
        }

        // La sonda de conectividad tarda unos ms y mientras reporta "sin
        // conexión": sin esperarla, `downloadLastest` abortaría y el redirect
        // sería en falso.
        final connectivity = ref.watch(connectivityProvider);
        return connectivity.when(
          loading: () => _OperatorLoadingShimmer(operatorId: widget.operatorId),
          error: (Object e, StackTrace st) {
            _redirectOperators();
            return const _OperatorLoadingShimmer(operatorId: '');
          },
          data: (_) {
            if (!ref.watch(effectiveIsConnectedProvider)) {
              _redirectOperators();
              return const _OperatorLoadingShimmer(operatorId: '');
            }
            if (!_downloadAttempted) {
              _downloadAttempted = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  ref.read(currentServerNotifierProvider).downloadLastest();
                }
              });
            }
            return _OperatorLoadingShimmer(operatorId: widget.operatorId);
          },
        );
      },
      data: (operators) {
        final op = _resolve(operators);
        if (op == null) {
          _redirectOperators();
          return const _OperatorLoadingShimmer(operatorId: '');
        }
        return OperatorInfoSkeletonPage(
          operator: op,
          initialTabIndex: _initialTabIndex,
        );
      },
    );

    return ImageFetchScopeHost(child: content);
  }
}

/// Shimmer mientras `operatorListProvider` está en carga o descarga los datos
/// (misma textura que `OperatorInfoPlaceholder`, sin datos de operador aún).
class _OperatorLoadingShimmer extends StatelessWidget {
  const _OperatorLoadingShimmer({
    required this.operatorId,
  });

  final String operatorId;

  Widget _block({
    required double height,
    double? width,
    double radius = 16.0,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6.0),
      width: width ?? double.maxFinite,
      height: height,
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final backColor = Theme.of(context).colorScheme.surfaceContainer;
    final frontColor = Theme.of(context).colorScheme.surfaceContainerHighest;

    final shimmerGradient = LinearGradient(
      colors: [
        backColor,
        frontColor,
        backColor,
      ],
      stops: const [
        0.1,
        0.3,
        0.4,
      ],
      begin: const Alignment(-1.0, -0.3),
      end: const Alignment(1.0, 0.3),
      tileMode: TileMode.clamp,
    );

    // No-compacto replica la geometría de `OperatorInfoPlaceholder`.
    final bool compact = context.isCompact;
    final List<Widget> contentSlivers =
        compact ? _compactSlivers() : _wideSlivers(context);

    return Shimmer(
      linearGradient: shimmerGradient,
      child: Scaffold(
        extendBody: true,
        body: CustomScrollView(
          slivers: [
            SliverAppBar.medium(
              title: Text(operatorId),
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () =>
                    context.canPop() ? context.pop() : context.go('/operators'),
              ),
            ),
            ...contentSlivers,
          ],
        ),
        bottomNavigationBar: compact
            ? ShimmerLoadingMask(
                child: Container(
                  padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
                  width: MediaQuery.sizeOf(context).width,
                  height: 128,
                  decoration: const BoxDecoration(
                    color: Colors.black,
                  ),
                ),
              )
            : const SkeletonBottomPill(),
      ),
    );
  }

  /// Rama compact: shimmer original de móvil.
  List<Widget> _compactSlivers() {
    return [
      SliverList.list(
        children: [
          ShimmerLoadingMask(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _block(height: 220.0, radius: 4.0),
                  _block(height: 14.0, width: 128.0),
                  _block(height: 14.0),
                  _block(height: 14.0, width: 86.0),
                  const SizedBox(height: 12.0),
                  _block(height: 180.0, radius: 8.0),
                  _block(height: 180.0, radius: 8.0),
                ],
              ),
            ),
          ),
        ],
      ),
    ];
  }

  /// Rama no-compacta: replica la geometría real de la ficha (cabecera
  /// acotada, avatar a 250, pestaña secundaria centrada y cuerpo a 900/1280).
  /// Sin `Column(stretch)` ni `double.maxFinite`: los anchos los acotan los
  /// `ConstrainedBox`.
  List<Widget> _wideSlivers(BuildContext context) {
    return [
      SliverList.list(
        children: [
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: operatorInfoContentCap(context)),
              child: ShimmerLoadingMask(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Caja del avatar 250×250, con la misma cadena de
                      // padding/margen que la imagen real de la ficha.
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 250),
                        child: Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: Container(
                            margin: const EdgeInsets.all(10.0),
                            width: double.infinity,
                            height: 214,
                            decoration: BoxDecoration(
                              color: Colors.black,
                              borderRadius: BorderRadius.circular(4.0),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 720),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _block(height: 14.0, width: 128.0),
                              _block(height: 14.0, width: double.infinity),
                              _block(height: 14.0, width: 86.0),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          skeletonWideSecondaryTabs(),
          const SizedBox(height: 20),
        ],
      ),
      SliverToBoxAdapter(child: _wideBody(context)),
    ];
  }

  /// Cuerpo no-compacto: columna única hasta 1200; por encima, dos columnas
  /// separadas 24 px con tope `kWideContentCap`.
  Widget _wideBody(BuildContext context) {
    if (MediaQuery.sizeOf(context).width < 1200) {
      return Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: operatorInfoContentCap(context)),
          child: ShimmerLoadingMask(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _block(height: 180.0, width: double.infinity, radius: 8.0),
                _block(height: 180.0, width: double.infinity, radius: 8.0),
              ],
            ),
          ),
        ),
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: operatorInfoContentCap(context)),
        child: ShimmerLoadingMask(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _block(height: 180.0, width: double.infinity, radius: 8.0),
                    ],
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _block(height: 180.0, width: double.infinity, radius: 8.0),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
