import 'package:flutter_riverpod/flutter_riverpod.dart';
// ignore_for_file: public_member_api_docs, sort_constructors_first
import 'package:flutter/material.dart';
import 'package:sagahelper/providers/operator_context_provider.dart';
import 'package:styled_text/styled_text.dart';

import 'package:sagahelper/components/entity_card.dart';
import 'package:sagahelper/components/range_tile.dart';
import 'package:sagahelper/components/styled_buttons.dart';
import 'package:sagahelper/components/entity.dart';
import 'package:sagahelper/models/operator.dart';
import 'package:sagahelper/providers/style_provider.dart';
import 'package:sagahelper/utils/extensions.dart';

List<Map> talentCandidates(Object? talent) {
  if (talent is! Map) return const <Map>[];
  final Object? candidates = talent["candidates"];
  if (candidates is! List) return const <Map>[];
  return candidates.whereType<Map>().toList(growable: false);
}

int talentCandidateElite(Map candidate) {
  final Object? condition = candidate["unlockCondition"];
  final Object? rawPhase = condition is Map ? condition["phase"] : null;
  return int.tryParse('${rawPhase ?? ''}'.replaceFirst('PHASE_', '')) ?? 0;
}

int talentCandidatePotential(Map candidate) {
  final Object? raw = candidate["requiredPotentialRank"];
  if (raw is num) return raw.toInt();
  if (raw is String) return int.tryParse(raw.trim()) ?? 0;
  return 0;
}

/// Descarta talentos placeholder (sin nombre ni descripción) y variantes de
/// datos futuros (fase > E2), que no son talentos jugables.
bool isOperatorTalentVisible(Object? value) {
  if (value is! Map || value["isHideTalent"] == true) return false;
  final List<Map> candidates = talentCandidates(value);
  if (candidates.isEmpty) return false;
  return candidates.any((Map candidate) {
    if (candidate["isHideTalent"] == true) return false;
    if (talentCandidateElite(candidate) > 2) return false;
    final String name = '${candidate["name"] ?? ''}'.trim();
    final String description = '${candidate["description"] ?? ''}'.trim();
    return name.isNotEmpty || description.isNotEmpty;
  });
}

class OperatorTalents extends ConsumerStatefulWidget {
  const OperatorTalents({
    super.key,
    required this.operator,
  });
  final Operator operator;

  @override
  ConsumerState<OperatorTalents> createState() => _OperatorTalentsState();
}

class _OperatorTalentsState extends ConsumerState<OperatorTalents> {
  int? localElite;
  int? localPotential;
  List<int> talentElites = [];
  List<int> talentPots = [];

  late final List<Map> _talents;
  late int currentElite;
  late int currentPotential;

  @override
  void initState() {
    super.initState();
    currentElite = ref.read(operatorContextProvider).elite;
    currentPotential = ref.read(operatorContextProvider).potential;

    _talents = widget.operator.talents
        .where(isOperatorTalentVisible)
        .cast<Map>()
        .toList(growable: false);

    for (final Map talent in _talents) {
      for (final Map candidate in talentCandidates(talent)) {
        final int elite = talentCandidateElite(candidate);
        if (!talentElites.contains(elite)) {
          talentElites.add(elite);
        }

        final int potential = talentCandidatePotential(candidate);
        if (!talentPots.contains(potential)) {
          talentPots.add(potential);
        }
      }
    }
    talentElites.sort();
    talentPots.sort();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (currentElite != ref.read(operatorContextProvider).elite &&
        localElite != null) {
      localElite = null;
    }
    if (currentPotential != ref.read(operatorContextProvider).potential &&
        localPotential != null) {
      localPotential = null;
    }
  }

  void setLocalElite(int elite) {
    setState(() {
      localElite = elite;
    });
  }

  void setLocalPotential(int pot) {
    setState(() {
      localPotential = pot;
    });
  }

  @override
  Widget build(BuildContext context) {
    currentElite = ref.watch(operatorContextProvider.select((p) => p.elite));
    currentPotential =
        ref.watch(operatorContextProvider.select((p) => p.potential));
    final tagsAsArknights = ref.watch(styleProvider).tagsAsArknights;

    if (talentElites.isEmpty || talentPots.isEmpty) {
      return const SizedBox.shrink();
    }

    int minElite = talentElites.lastWhere(
      (e) => e <= currentElite,
      orElse: () => talentElites.first,
    );

    int minPot = talentPots.lastWhere(
      (e) => e <= currentPotential,
      orElse: () => talentPots.first,
    );

    return Container(
      width: double.maxFinite,
      padding: const EdgeInsets.all(24.0),
      margin: const EdgeInsets.only(bottom: 20.0),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(12.0),
      ),
      child: Column(
        children: List.generate(1 + _talents.length, (index) {
          if (index == 0) {
            return Row(
              mainAxisSize: MainAxisSize.max,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: List.generate(talentElites.length, (index) {
                    return LilButton(
                      selected: talentElites[index] == (localElite ?? minElite),
                      fun: () => setLocalElite(talentElites[index]),
                      icon: ImageIcon(
                        AssetImage(
                          'assets/elite/elite_${talentElites[index]}.png',
                        ),
                        color: Colors.grey[200],
                      ),
                    );
                  }),
                ),
                Row(
                  children: List.generate(talentPots.length, (index) {
                    return LilButton(
                      selected: talentPots[index] == (localPotential ?? minPot),
                      fun: () => setLocalPotential(talentPots[index]),
                      icon: Image.asset(
                        'assets/pot/potential_${talentPots[index]}_small.png',
                        scale: talentPots.length < 4 ? 1 : 1.5,
                      ),
                    );
                  }),
                ),
              ],
            );
          } else {
            Map? candidate;
            for (final Map value in talentCandidates(_talents[index - 1])) {
              if ((localElite ?? minElite) >= talentCandidateElite(value) &&
                  (localPotential ?? minPot) >=
                      talentCandidatePotential(value)) {
                candidate = value;
              }
            }

            if (candidate != null && candidate["isHideTalent"] == true) {
              return null;
            }

            bool unlocked = (candidate != null);

            final String? talentText =
                (candidate?["description"] as String?)?.akRichTextParser();

            return Card.filled(
              margin: const EdgeInsets.only(top: 12.0),
              child: Container(
                width: double.maxFinite,
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      margin: const EdgeInsets.only(bottom: 8.0),
                      decoration: BoxDecoration(
                        color: unlocked
                            ? Theme.of(context).colorScheme.primary
                            : null,
                        borderRadius: BorderRadius.circular(12),
                        border: unlocked
                            ? Border.all(
                                color: Theme.of(context).colorScheme.primary,
                              )
                            : Border.all(
                                color: Theme.of(context).colorScheme.outline,
                              ),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12.0,
                        vertical: 2.0,
                      ),
                      child: Text(
                        talentCandidates(_talents[index - 1]).first["name"] ??
                            '',
                        style: TextStyle(
                          color: unlocked
                              ? Theme.of(context).colorScheme.onPrimary
                              : Theme.of(context).colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.ease,
                      child: SizedBox(
                        width: double.maxFinite,
                        child: StyledText(
                          text: unlocked
                              ? talentText ?? ''
                              : '<icon src="assets/sortIcon/lock.png"/> Unlocks at Elite $index',
                          tags: tagsAsArknights,
                          textAlign: TextAlign.start,
                          async: true,
                        ),
                      ),
                    ),

                    // extra slots
                    AnimatedSize(
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.ease,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          // fck tomimi
                          if (candidate?["rangeId"] != null &&
                              _hasRangeOverride(candidate))
                            Expanded(
                              child: RangeTile.smol(candidate?["rangeId"]),
                            ),

                          //fck summoners
                          if (candidate?["tokenKey"] != null)
                            Expanded(
                              child: EntityCard(
                                entity: Entity.fromId(
                                  id: candidate!["tokenKey"],
                                  ref: ref,
                                  elite: localElite ?? currentElite,
                                  pot: localPotential ?? currentPotential,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }
        }).nullParser(),
      ),
    );
  }
}

bool _hasRangeOverride(Map? candidate) {
  final Object? blackboard = candidate?["blackboard"];
  if (blackboard is! List) return false;
  for (final Object? entry in blackboard) {
    if (entry is Map &&
        entry["key"] == "talent_override_rangeid_flag" &&
        entry["value"] == 1.0) {
      return true;
    }
  }
  return false;
}
