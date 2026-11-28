import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/models/filters.dart';
import 'package:sagahelper/models/operator.dart';
import 'package:sagahelper/core/freeze_probe.dart';
import 'package:sagahelper/core/net.dart';
import 'package:sagahelper/providers/cache_provider.dart';
import 'package:sagahelper/providers/config_provider.dart';
import 'package:sagahelper/providers/favorites_provider.dart';
import 'package:sagahelper/providers/operator_search_provider.dart';
import 'package:sagahelper/providers/server_provider.dart';

/// Debe ser top-level: se ejecuta en otro isolate vía `compute`.
List<Operator> parseOperators(List<List<String>> input) {
  var operatorsparsed = (jsonDecode(input[0][0]) as Map<String, dynamic>);
  operatorsparsed.addEntries(
    ((jsonDecode(input[1][1]) as Map<String, dynamic>)["patchChars"] as Map<String, dynamic>)
        .entries,
  );
  final loreInfo = jsonDecode(input[0][1]) as Map<String, dynamic>;
  final voiceInfo = jsonDecode(input[0][2]) as Map<String, dynamic>;
  final skinInfo = jsonDecode(input[0][3]) as Map<String, dynamic>;
  final modtable = jsonDecode(input[0][6]) as Map<String, dynamic>;
  final baseSkillInfo =
      (jsonDecode(input[0][7]) as Map<String, dynamic>)["chars"] as Map<String, dynamic>;
  final charPatch = jsonDecode(input[1][1]) as Map<String, dynamic>;

  List<Operator> opsLists = [];
  operatorsparsed.forEach((key, value) {
    if ((value['subProfessionId'] as String).startsWith('notchar') ||
        key.startsWith('trap') ||
        key.startsWith('token') ||
        value['isNotObtainable'] == true) {
    } else {
      opsLists.add(
        Operator.fromJson(
          key,
          value,
          loreInfo['handbookDict'],
          voiceInfo,
          skinInfo['charSkins'],
          baseSkillInfo,
          modtable["charEquip"],
          charPatch,
        ),
      );
    }
  });

  return opsLists;
}

/// Reintento de Riverpod compartido por los dos FutureProviders de la ficha.
///
/// * errores no transitorios → sin reintentos: `FormatException('Update
///   gamedata')` (faltan archivos locales) y respuestas 4xx (repitirlas solo
///   empeora el throttle),
/// * el resto (timeout/red/5xx ya tratados por `withRetry`) → hasta 3
///   reintentos con backoff 0,5 / 1 / 2 s, igual que el perfil datos.
Duration? _netRetry(int retryCount, Object error) {
  if (error is FormatException) return null;
  if (error is NetException &&
      error.kind == NetErrorKind.http &&
      (error.statusCode ?? 500) < 500) {
    return null;
  }
  if (retryCount >= 3) return null;
  return Duration(milliseconds: 500 << retryCount);
}

final operatorListProvider = FutureProvider<List<Operator>>(
  (ref) async {
    // `select` acota la dependencia a los datos de operadores.
    final isCachedOperatorData = ref.watch(cacheProvider.select((p) => p.operatorDataCached));
    final cacheProv = ref.read(cacheProvider);
    final currentServerState = ref.watch(currentServerStateProvider);
    final currentServerNotifier = ref.read(currentServerNotifierProvider);

    FreezeProbe.phase('op:enter');

    if (isCachedOperatorData &&
        currentServerState.server == cacheProv.cachedServer?.server &&
        currentServerState.version == cacheProv.cachedServer?.version) {
      FreezeProbe.phase('op:cache-hit');
      return Future<List<Operator>>.value(cacheProv.cachedListOperator);
    }

    final bool checkfiles = await currentServerNotifier.existFiles(GameFile.kOpFiles);
    FreezeProbe.phase('op:exist');

    if (!checkfiles) throw const FormatException('Update gamedata');

    final List<String> fileString = [];

    for (String filepath in GameFile.kOpFiles) {
      fileString.add(
        await currentServerNotifier.getFile(filepath),
      );
    }

    List<String> misc = [];

    for (String filepath in GameFile.kMetadataFiles) {
      misc.add(
        await currentServerNotifier.getFile(filepath),
      );
    }

    final List<List<String>> input = [fileString, misc];
    FreezeProbe.phase('op:files-read');

    List<Operator> completedList = await compute(parseOperators, input);
    FreezeProbe.phase('op:compute-done');

    ref.read(cacheProvider.notifier).update(
          (c) => c.copyWith(
            cachedListOperator: completedList,
            cachedServer: currentServerState,
            cachedRangeTable: jsonDecode(fileString[4]) as Map<String, dynamic>,
            cachedSkillTable: jsonDecode(fileString[5]) as Map<String, dynamic>,
            cachedModInfoTable: jsonDecode(fileString[6]) as Map<String, dynamic>,
            cachedBaseSkillTable: (jsonDecode(fileString[7]) as Map<String, dynamic>)["buffs"]
                as Map<String, dynamic>,
            cachedModStatsTable: jsonDecode(fileString[8]) as Map<String, dynamic>,
            cachedTeamTable: jsonDecode(misc[0]) as Map<String, dynamic>,
            cachedCharPatch: jsonDecode(misc[1]) as Map<String, dynamic>,
            cachedCharMeta: jsonDecode(misc[2]) as Map<String, dynamic>,
            cachedGamedataConst: jsonDecode(misc[3]) as Map<String, dynamic>,
            cachedCharTable: jsonDecode(fileString[0]) as Map<String, dynamic>,
            cachedGachaTable: jsonDecode(misc[4]) as Map<String, dynamic>,
          ),
        );
    FreezeProbe.phase('op:decodes-done');

    return completedList;
  },
  retry: _netRetry,
);

final filteredOperatorListProvider = FutureProvider<List<Operator>>(
  (ref) async {
    final filteringProvider = ref.watch(operatorSearchProvider);
    final sortingType = ref.watch(configProvider.select((p) => p.operatorSortingType));
    final sortingReversed = ref.watch(configProvider.select((p) => p.useOperatorSortingReversed));
    final favoritePriority = ref.watch(configProvider.select((p) => p.favoritePriority));
    final favorites = ref.watch(favoritesProvider);
    final cacheProv = ref.read(cacheProvider);
    FreezeProbe.phase('flt:wait-list');
    List<Operator> list = await ref.watch(operatorListProvider.future);
    FreezeProbe.phase('flt:list-ready');

    if (filteringProvider.isSearching && filteringProvider.searchFilterString != '') {
      list = list
          .where(
            (op) => op.names.any(
              (name) =>
                  name.toLowerCase().contains(filteringProvider.searchFilterString.toLowerCase()),
            ),
          )
          .toList();
    }

    if (filteringProvider.operatorFilters.isNotEmpty) {
      final whitelist = <FilterType, List<String>>{};
      final blacklist = <FilterType, List<String>>{};

      for (final filter in filteringProvider.operatorFilters.entries) {
        switch (filter.value.mode) {
          case FilterMode.whitelist:
            whitelist.update(
              filter.value.type,
              (value) {
                value.add(filter.value.key.toLowerCase());
                return value;
              },
              ifAbsent: () => [filter.value.key.toLowerCase()],
            );

          case FilterMode.blacklist:
            blacklist.update(
              filter.value.type,
              (value) {
                value.add(filter.value.key.toLowerCase());
                return value;
              },
              ifAbsent: () => [filter.value.key.toLowerCase()],
            );
        }
      }

      list = list.where((op) {
        bool test = true;

        for (var rule in whitelist.entries) {
          switch (rule.key) {
            case FilterType.rarity:
              test = rule.value.contains('r${op.rarity.toString()}');

            case FilterType.profession:
              test = rule.value.contains(op.profession.toLowerCase());

            case FilterType.subprofession:
              test = rule.value.contains(op.subProfessionId.toLowerCase());

            case FilterType.faction:
              if (op.factionIds == null) {
                test = false;
              } else {
                test = op.factionIds!.any((element) => rule.value.contains(element.toLowerCase()));
              }
            case FilterType.extra:
              List<String> values = [];
              if (op.modules != null) values.add('has_module');
              final equipDict = cacheProv.cachedModInfoTable?["equipDict"] as Map<String, dynamic>?;
              if (op.modules != null && equipDict != null) {
                for (final modCodename in op.modules!) {
                  final modInfo = equipDict[modCodename] as Map<String, dynamic>?;
                  if (modInfo != null) {
                    final typeIcon = (modInfo["typeIcon"] as String?)?.toLowerCase() ?? '';
                    if (typeIcon.startsWith('isw')) {
                      values.add(CustomFilterTags.hasISModule.tag);
                    }
                    if (typeIcon.startsWith('ra')) {
                      values.add(CustomFilterTags.hasRAModule.tag);
                    }
                  }
                }
              }

              test = values.any((e) => rule.value.contains(e.toLowerCase()));
            case FilterType.voicelang:
              final voiceDict = op.voiceLangDict['dict'] ??
                  op.voiceLangDict['voiceLangInfoDataDict'] as Map<String, dynamic>?;
              test = voiceDict != null &&
                  rule.value.any((lang) => voiceDict.containsKey(lang.toUpperCase()));
            case FilterType.position:
              test = rule.value.contains(op.position.toLowerCase());
            case FilterType.tag:
              test = op.tagList.any((element) => rule.value.contains(element.toLowerCase()));
          }
          if (test == false) break;
        }

        for (var rule in blacklist.entries) {
          switch (rule.key) {
            case FilterType.rarity:
              if (rule.value.contains('r${op.rarity.toString()}')) test = false;

            case FilterType.profession:
              if (rule.value.contains(op.profession.toLowerCase())) test = false;

            case FilterType.subprofession:
              if (rule.value.contains(op.subProfessionId.toLowerCase())) test = false;

            case FilterType.faction:
              if (op.factionIds == null) {
                test = false;
              } else {
                if (op.factionIds!.any((element) => rule.value.contains(element.toLowerCase()))) {
                  test = false;
                }
              }

            case FilterType.extra:
              List<String> values = [];
              if (op.modules != null) values.add(CustomFilterTags.hasModule.tag);
              final equipDict = cacheProv.cachedModInfoTable?["equipDict"] as Map<String, dynamic>?;
              if (op.modules != null && equipDict != null) {
                for (final modCodename in op.modules!) {
                  final modInfo = equipDict[modCodename] as Map<String, dynamic>?;
                  if (modInfo != null) {
                    final typeIcon = (modInfo["typeIcon"] as String?)?.toLowerCase() ?? '';
                    if (typeIcon.startsWith('isw')) {
                      values.add(CustomFilterTags.hasISModule.tag);
                    }
                    if (typeIcon.startsWith('ra')) {
                      values.add(CustomFilterTags.hasRAModule.tag);
                    }
                  }
                }
              }

              if (values.any((e) => rule.value.contains(e.toLowerCase()))) test = false;
            case FilterType.voicelang:
              final voiceDict = op.voiceLangDict['dict'] ??
                  op.voiceLangDict['voiceLangInfoDataDict'] as Map<String, dynamic>?;
              if (voiceDict != null &&
                  rule.value.any((lang) => voiceDict.containsKey(lang.toUpperCase()))) {
                test = false;
              }
            case FilterType.position:
              if (rule.value.contains(op.position.toLowerCase())) test = false;
            case FilterType.tag:
              if (op.tagList.any((element) => rule.value.contains(element.toLowerCase()))) {
                test = false;
              }
          }
        }

        return test;
      }).toList();
    }

    switch (sortingType) {
      case OperatorSortingType.rarity:
        list.sort((a, b) {
          int cmp = b.rarity.compareTo(a.rarity);
          if (cmp != 0) return cmp;
          // Desempate por orden de creación (número del id).
          return int.parse(a.id.split('_')[1]).compareTo(int.parse(b.id.split('_')[1]));
        });

      case OperatorSortingType.alphabetical:
        list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

      case OperatorSortingType.creation:
        list.sort(
          (a, b) => int.parse(a.id.split('_')[1]).compareTo(int.parse(b.id.split('_')[1])),
        );
    }

    if (sortingReversed) list = list.reversed.toList();

    if (favoritePriority && favorites.isNotEmpty) {
      final favOps = list.where((op) => favorites.contains(op.id)).toList();
      final nonFavOps = list.where((op) => !favorites.contains(op.id)).toList();
      list = [...favOps, ...nonFavOps];
    }

    FreezeProbe.phase('flt:done');
    return list;
  },
  retry: _netRetry,
);
