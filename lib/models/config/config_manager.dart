import 'dart:convert';

import 'package:flutter/material.dart' show ThemeMode;
import 'package:hive_ce/hive.dart';
import 'package:sagahelper/core/account/account_url.dart';
import 'package:sagahelper/core/operator_grid.dart'
    show normalizeOperatorColumns;
import 'package:sagahelper/core/themes.dart' show allCustomThemes, dynamicTheme;
import 'package:sagahelper/models/config/persistent_settings.dart';
import 'package:sagahelper/models/config/types.dart' show OperatorDisplayMode;
import 'package:sagahelper/models/entities/catalog_options.dart';
import 'package:sagahelper/models/filters.dart' show OperatorSortingType;
import 'package:sagahelper/providers/server_provider.dart' show Server;
import 'package:shared_preferences/shared_preferences.dart';

enum ConfigKeys {
  /// Can save either [int] or [Enum]
  currentServer('currentServerIndex'),

  homeHour12Format('homeHour12Format'),

  homeShowDate('homeShowDate'),

  homeShowSeconds('homeShowSeconds'),

  homeCompactMode('homeCompactMode'),

  nickname('nickname'),

  operatorSearchDelegate('operatorSearchDelegate'),

  /// Save [int] — columnas explícitas del grid de operators.
  /// 0 = Auto (fórmula por breakpoint), 2–16 = manda el usuario.
  /// Sólo se conserva como origen de la migración a
  /// [operatorGridColumnsByMode]; la clave no se borra para permitir rollback.
  operatorGridColumns('operatorGridColumns'),

  /// Save [String] — columnas del grid POR MODO en 1 sola clave JSON:
  /// `{"avatar":0,"portrait":0,"splash":0}` (claves = nombre del enum,
  /// valores = int; 0 = Auto por modo; el rango vigente varía por modo y
  /// breakpoint — ver `core/operator_grid.dart`). Sustituye al valor
  /// global [operatorGridColumns] en la UI y en el grid.
  operatorGridColumnsByMode('operatorGridColumnsByMode'),

  /// Can save either [int] or [Enum]
  operatorDisplayMode('operatorDisplayModeIndex'),

  /// Can save either [int] or [Enum]
  operatorSortingType('operatorSortingTypeIndex'),

  useOperatorSortingReversed('useOperatorSortingReversed'),

  /// Save index [int]
  customTheme('customThemeIndex'),

  /// Can save either [int] or [Enum]
  themeMode('themeModeIndex'),

  usePureDarkTheme('usePureDarkTheme'),

  useTranslucentUi('useTranslucentUi'),

  useClassicDialogBox('useClassicDialogBox'),

  opInfoMenuShowAdvanced('opInfo_menuShowAdvanced'),

  homeNotificationRequestAccepted('home_NotificationRequestAccepted'),

  checkGamedataUpdatesOnStart('settings_checkGamedataUpdatesOnStart'),

  checkAppUpdatesOnStart('settings_checkAppUpdatesOnStart'),

  offlineMode('settings_offlineMode'),

  favoritePriority('operator_favoritePriority'),

  showFavoriteBadge('operator_showFavoriteBadge'),

  useOperatorColorTheme('settings_useOperatorColorTheme'),

  audioDownloadConfirmation('settings_audioDownloadConfirmation'),

  /// Marca los operadores añadidos en la última actualización de gamedata.
  showNewOperatorBadge('operator_showNewBadge'),

  /// Ajustes del visor de entidades (JSON): tipos visibles, variantes,
  /// enemigos ocultos y columnas.
  entityViewerSettings('entityViewerSettings'),

  /// URL del arkprtserver usado por la feature de cuenta.
  accountBaseUrl('accountBaseUrl');

  final String key;

  const ConfigKeys(this.key);
}

/// Las claves de [ConfigKeys] se guardan en una sola box Hive `config` con
/// acceso manual a [Box] (sin codegen, sin `@HiveType` — patrón de
/// `favorites_manager.dart`). El contrato [loadSettings]/[saveSetting] se
/// conserva ⇒ los consumidores no cambian.
class ConfigManager {
  /// Marca de la migración ÚNICA a Hive: si la box `config` ya tiene esta
  /// clave, no se vuelve a copiar desde SharedPreferences.
  static const String migratedKey = 'migrated';

  final Box<dynamic> _box;

  const ConfigManager(this._box);

  /// Migración ÚNICA de las claves de [ConfigKeys] desde SharedPreferences a
  /// la box Hive `config`:
  ///
  /// - Sólo corre si la box aún no tiene la marca [migratedKey].
  /// - Lee cada clave con la MISMA API/clave SIN prefijo `flutter.` (el
  ///   prefijo lo gestiona el propio plugin por plataforma).
  /// - NO borra nada de SharedPreferences ⇒ rollback/fallback para versiones
  ///   antiguas de la app.
  /// - La marca se escribe la ÚLTIMA: si el proceso se interrumpe antes, el
  ///   siguiente arranque repite la copia (idempotente, mismos valores).
  static Future<void> migrateFromPreferences(
    Box<dynamic> box,
    SharedPreferencesWithCache prefs,
  ) async {
    if (box.get(migratedKey) == true) {
      return;
    }
    for (final ConfigKeys config in ConfigKeys.values) {
      final Object? value = prefs.get(config.key);
      if (value != null) {
        await box.put(config.key, value);
      }
    }
    await box.put(migratedKey, true);
  }

  static T _atIndex<T>(List<T> values, int? index, T fallback) {
    if (index == null || index < 0 || index >= values.length) {
      return fallback;
    }
    return values[index];
  }

  PersistentSettings loadSettings() {
    final settingNickname = _getString(ConfigKeys.nickname);

    return PersistentSettings(
      currentServer: _atIndex(
        Server.values,
        _getInt(ConfigKeys.currentServer),
        Server.en,
      ),
      homeCompactMode: _getBool(ConfigKeys.homeCompactMode) ?? false,
      homeHour12Format: _getBool(ConfigKeys.homeHour12Format) ?? false,
      homeShowDate: _getBool(ConfigKeys.homeShowDate) ?? true,
      homeShowSeconds: _getBool(ConfigKeys.homeShowSeconds) ?? false,
      nickname: settingNickname == '' ? null : settingNickname,
      operatorDisplayMode: _atIndex(
        OperatorDisplayMode.values,
        _getInt(ConfigKeys.operatorDisplayMode),
        OperatorDisplayMode.avatar,
      ),
      operatorSearchDelegate: _getInt(ConfigKeys.operatorSearchDelegate) ?? 4,
      operatorGridColumns: _getInt(ConfigKeys.operatorGridColumns) ?? 0,
      operatorGridColumnsByMode: _loadOperatorGridColumnsByMode(),
      operatorSortingType: _atIndex(
        OperatorSortingType.values,
        _getInt(ConfigKeys.operatorSortingType),
        OperatorSortingType.rarity,
      ),
      useOperatorSortingReversed:
          _getBool(ConfigKeys.useOperatorSortingReversed) ?? false,
      customTheme: _atIndex(
        allCustomThemes,
        _getInt(ConfigKeys.customTheme),
        allCustomThemes.isEmpty ? dynamicTheme : allCustomThemes.first,
      ),
      themeMode: _atIndex(
        ThemeMode.values,
        _getInt(ConfigKeys.themeMode),
        ThemeMode.system,
      ),
      useClassicDialogBox: _getBool(ConfigKeys.useClassicDialogBox) ?? false,
      usePureDarkTheme: _getBool(ConfigKeys.usePureDarkTheme) ?? false,
      useTranslucentUi: _getBool(ConfigKeys.useTranslucentUi) ?? false,
      homeNotificationRequestAccepted:
          _getBool(ConfigKeys.homeNotificationRequestAccepted) ?? false,
      opInfoMenuShowAdvanced:
          _getBool(ConfigKeys.opInfoMenuShowAdvanced) ?? false,
      checkGamedataUpdatesOnStart:
          _getBool(ConfigKeys.checkGamedataUpdatesOnStart) ?? true,
      checkAppUpdatesOnStart:
          _getBool(ConfigKeys.checkAppUpdatesOnStart) ?? true,
      offlineMode: _getBool(ConfigKeys.offlineMode) ?? false,
      favoritePriority: _getBool(ConfigKeys.favoritePriority) ?? true,
      showFavoriteBadge: _getBool(ConfigKeys.showFavoriteBadge) ?? true,
      useOperatorColorTheme:
          _getBool(ConfigKeys.useOperatorColorTheme) ?? false,
      audioDownloadConfirmation:
          _getBool(ConfigKeys.audioDownloadConfirmation) ?? true,
      showNewOperatorBadge: _getBool(ConfigKeys.showNewOperatorBadge) ?? true,
      entityViewerOptions: CatalogOptions.fromJsonString(
        _getString(ConfigKeys.entityViewerSettings),
      ),
      accountBaseUrl:
          normalizeAccountBaseUrl(_getString(ConfigKeys.accountBaseUrl)),
    );
  }

  /// Lecturas tipadas de la box: clave ausente o tipo inesperado (dato
  /// corrupto / migración a medias) ⇒ `null` y manda el default de
  /// [loadSettings]; nunca se lanza.
  int? _getInt(ConfigKeys key) {
    final Object? value = _box.get(key.key);
    return value is int ? value : null;
  }

  bool? _getBool(ConfigKeys key) {
    final Object? value = _box.get(key.key);
    return value is bool ? value : null;
  }

  String? _getString(ConfigKeys key) {
    final Object? value = _box.get(key.key);
    return value is String ? value : null;
  }

  /// Carga el mapa de columnas por modo desde su clave JSON única
  /// (`operatorGridColumnsByMode`).
  ///
  /// - Clave ausente (primera carga tras el update) ⇒ se SIEMBRA el mapa con
  ///   el valor legacy `operatorGridColumns` (int, default 0) en los 3 modos.
  ///   La clave legacy SE CONSERVA ⇒ rollback sin pérdida; mientras no se
  ///   guarde desde la UI la clave nueva no existe y la siembra se repite en
  ///   cada carga (idempotente, mismo valor).
  /// - Clave presente ⇒ `jsonDecode` a `Map<OperatorDisplayMode,int>`: claves
  ///   desconocidas se IGNORAN y las que sobreviven pasan por [_asColumns]
  ///   (valor raro ⇒ 0 = Auto), normalizando SIN contexto de breakpoint (unión
  ///   compact/no-compact — ver `normalizeOperatorColumns`); el clamp fino al
  ///   breakpoint real lo hace el grid/popup al usar el valor.
  /// - JSON corrupto (edición manual) ⇒ no se tira la app: se re-siembra desde
  ///   el valor legacy.
  Map<OperatorDisplayMode, int> _loadOperatorGridColumnsByMode() {
    final int legacy = _getInt(ConfigKeys.operatorGridColumns) ?? 0;
    final String? raw = _getString(ConfigKeys.operatorGridColumnsByMode);

    if (raw == null) {
      return _seedFromLegacy(legacy);
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return _seedFromLegacy(legacy);
      }
      return {
        for (final OperatorDisplayMode mode in OperatorDisplayMode.values)
          mode: normalizeOperatorColumns(mode, _asColumns(decoded[mode.name])),
      };
    } catch (_) {
      return _seedFromLegacy(legacy);
    }
  }

  Map<OperatorDisplayMode, int> _seedFromLegacy(int legacy) {
    return {
      for (final OperatorDisplayMode mode in OperatorDisplayMode.values)
        mode: normalizeOperatorColumns(mode, legacy),
    };
  }

  /// Entrada del JSON ⇒ columna: sólo un `int` ≥ 0 vale (0 = Auto); el
  /// resto (string, double, bool, null, negativos… mano de usuarios y
  /// versiones viejas) ⇒ 0 = Auto, tolerado sin romper la carga.
  static int _asColumns(Object? value) =>
      value is int && value >= 0 ? value : 0;

  Future<void> saveSetting(ConfigKeys config, Object value) async {
    switch (value) {
      case Enum _:
        return await _box.put(config.key, value.index);
      case int _:
        return await _box.put(config.key, value);
      case double _:
        return await _box.put(config.key, value);
      case bool _:
        return await _box.put(config.key, value);
      case String _:
        return await _box.put(config.key, value);
      case List<String> _:
        return await _box.put(config.key, value);
      default:
        throw ArgumentError(
          'Tipo no soportado para Hive: ${value.runtimeType}',
        );
    }
  }
}
