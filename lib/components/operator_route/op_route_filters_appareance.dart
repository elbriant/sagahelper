import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:sagahelper/core/operator_grid.dart';
import 'package:sagahelper/core/responsive.dart';
import 'package:sagahelper/models/config/config_manager.dart';
import 'package:sagahelper/models/config/types.dart';
import 'package:sagahelper/providers/config_provider.dart';

class OpRouteFiltersAppareance extends ConsumerWidget {
  const OpRouteFiltersAppareance({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void setDisplayMode(OperatorDisplayMode mode) {
      ref.read(configProvider.notifier).updateSettings(ConfigKeys.operatorDisplayMode, mode);
    }

    final currentSearchDisplay = ref.watch(configProvider.select((p) => p.operatorDisplayMode));
    final showFavoriteBadge = ref.watch(configProvider.select((p) => p.showFavoriteBadge));
    final showNewOperatorBadge = ref.watch(configProvider.select((p) => p.showNewOperatorBadge));
    // Columnas por modo desde la clave JSON `operatorGridColumnsByMode` (0 =
    // Auto); rangos y fórmula viven en `core/operator_grid.dart`. La clave
    // global antigua solo se conserva para migración.
    final columnsByMode = ref.watch(configProvider.select((p) => p.operatorGridColumnsByMode));
    final bool compact = context.isCompact;
    final (int minCols, int maxCols) = operatorColumnsRange(currentSearchDisplay, compact);
    // Una pref fuera de rango (editada a mano o tras cambiar de breakpoint)
    // se clampa al rango vigente para que slider y grid coincidan.
    final int rawPref = columnsByMode[currentSearchDisplay] ?? 0;
    final bool isAuto = rawPref == 0;
    final int shownCols = effectiveColumns(
      mode: currentSearchDisplay,
      compact: compact,
      availableWidth: approxOperatorGridWidth(context),
      pref: rawPref,
    );

    // Reescribe el mapa COMPLETO: los demás modos conservan su valor.
    void saveColumns(int value) {
      final Map<OperatorDisplayMode, int> updated = {
        for (final MapEntry<OperatorDisplayMode, int> entry in columnsByMode.entries)
          entry.key: entry.value,
        currentSearchDisplay: value,
      };
      ref.read(configProvider.notifier).updateSettings(
            ConfigKeys.operatorGridColumnsByMode,
            jsonEncode({
              for (final MapEntry<OperatorDisplayMode, int> entry in updated.entries)
                entry.key.name: entry.value,
            }),
          );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const ListTile(title: Text('Cards')),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 24.0,
          ),
          child: Wrap(
            spacing: 10,
            children: [
              ChoiceChip(
                label: const Text('Avatar'),
                selected: currentSearchDisplay == OperatorDisplayMode.avatar,
                onSelected: (_) => setDisplayMode(OperatorDisplayMode.avatar),
              ),
              ChoiceChip(
                label: const Text('Portrait'),
                selected: currentSearchDisplay == OperatorDisplayMode.portrait,
                onSelected: (_) => setDisplayMode(OperatorDisplayMode.portrait),
              ),
              // Splash 3:4 (también en compact); el índice va al final del
              // enum para no cambiar las claves persistidas.
              ChoiceChip(
                label: const Text('Splash'),
                selected: currentSearchDisplay == OperatorDisplayMode.splash,
                onSelected: (_) => setDisplayMode(OperatorDisplayMode.splash),
              ),
            ],
          ),
        ),
        // Slider con el rango vigente del modo + chip Auto (0). Con Auto
        // activo muestra el valor efectivo; arrastrarlo lo vuelve manual.
        Row(
          mainAxisSize: MainAxisSize.max,
          children: [
            const Expanded(
              flex: 3,
              child: Center(child: Text('Cards per row')),
            ),
            Expanded(
              flex: 7,
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('$minCols'),
                    Expanded(
                      child: Slider(
                        value: shownCols.toDouble(),
                        min: minCols.toDouble(),
                        max: maxCols.toDouble(),
                        divisions: maxCols - minCols,
                        label: isAuto ? 'Auto ($shownCols)' : '$shownCols',
                        onChanged: (value) {
                          saveColumns(
                            clampOperatorColumns(currentSearchDisplay, compact, value.round()),
                          );
                        },
                      ),
                    ),
                    Text('$maxCols'),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 72,
                      child: Text(
                        isAuto ? 'Auto ($shownCols)' : '$shownCols',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(width: 4),
                    ChoiceChip(
                      label: const Text('Auto'),
                      selected: isAuto,
                      onSelected: (_) => saveColumns(0),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const Divider(),
        SwitchListTile(
          title: const Text('Show favorite badge'),
          subtitle: const Text('Display heart icon on favorite operators'),
          value: showFavoriteBadge,
          onChanged: (value) {
            ref.read(configProvider.notifier).updateSettings(ConfigKeys.showFavoriteBadge, value);
          },
        ),
        SwitchListTile(
          title: const Text('Show NEW badge'),
          subtitle: const Text('Highlight operators added in the last gamedata update'),
          value: showNewOperatorBadge,
          onChanged: (value) {
            ref.read(configProvider.notifier).updateSettings(ConfigKeys.showNewOperatorBadge, value);
          },
        ),
      ],
    );
  }
}
