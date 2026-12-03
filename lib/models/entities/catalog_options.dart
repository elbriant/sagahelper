import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sagahelper/models/entities/catalog_entry.dart';

/// Ajustes del visor de entidades: qué tipos se ven y qué variantes.
@immutable
class CatalogOptions {
  const CatalogOptions({
    required this.kinds,
    required this.showVariants,
    required this.showHiddenEnemies,
    this.columns = 0,
  });

  /// Por defecto se ven los enemigos, los tokens y los operadores no
  /// obtenibles; las trampas quedan ocultas (la mitad no tiene imagen).
  static const CatalogOptions defaults = CatalogOptions(
    kinds: <CatalogKind>{
      CatalogKind.enemy,
      CatalogKind.token,
      CatalogKind.unobtainableOperator,
    },
    showVariants: true,
    showHiddenEnemies: false,
  );

  final Set<CatalogKind> kinds;
  final bool showVariants;
  final bool showHiddenEnemies;

  /// Columnas del grid (0 = automático por ancho).
  final int columns;

  CatalogOptions copyWith({
    Set<CatalogKind>? kinds,
    bool? showVariants,
    bool? showHiddenEnemies,
    int? columns,
  }) {
    return CatalogOptions(
      kinds: kinds ?? this.kinds,
      showVariants: showVariants ?? this.showVariants,
      showHiddenEnemies: showHiddenEnemies ?? this.showHiddenEnemies,
      columns: columns ?? this.columns,
    );
  }

  Map<String, dynamic> toJson() => {
        'kinds': kinds.map((CatalogKind kind) => kind.name).toList(),
        'showVariants': showVariants,
        'showHiddenEnemies': showHiddenEnemies,
        'columns': columns,
      };

  String toJsonString() => jsonEncode(toJson());

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is CatalogOptions &&
            showVariants == other.showVariants &&
            showHiddenEnemies == other.showHiddenEnemies &&
            columns == other.columns &&
            setEquals(kinds, other.kinds);
  }

  @override
  int get hashCode => Object.hash(
        showVariants,
        showHiddenEnemies,
        columns,
        Object.hashAllUnordered(kinds),
      );

  /// Lee unos ajustes guardados. Un valor corrupto cae en los valores por
  /// defecto: nunca debe tumbar el arranque.
  static CatalogOptions fromJsonString(String? raw) {
    if (raw == null || raw.isEmpty) return defaults;
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map) return defaults;

      final Object? kinds = decoded['kinds'];
      final Set<CatalogKind> parsed = <CatalogKind>{};
      if (kinds is List) {
        for (final Object? kind in kinds) {
          if (kind is! String) continue;
          for (final CatalogKind value in CatalogKind.values) {
            if (value.name == kind) parsed.add(value);
          }
        }
      }
      if (parsed.isEmpty) return defaults;

      final Object? showVariants = decoded['showVariants'];
      final Object? showHidden = decoded['showHiddenEnemies'];
      final Object? columns = decoded['columns'];
      return CatalogOptions(
        kinds: parsed,
        showVariants: showVariants is bool ? showVariants : defaults.showVariants,
        showHiddenEnemies:
            showHidden is bool ? showHidden : defaults.showHiddenEnemies,
        columns: columns is int && columns >= 0 ? columns : defaults.columns,
      );
    } catch (_) {
      return defaults;
    }
  }
}
