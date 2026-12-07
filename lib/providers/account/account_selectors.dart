import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/models/account/account_operator.dart';
import 'package:sagahelper/models/account/account_snapshot.dart';
import 'package:sagahelper/models/materials/material_baseline.dart';
import 'package:sagahelper/providers/account/account_provider.dart';
import 'package:sagahelper/providers/operator_material_provider.dart';

class AccountBaselineSource implements OperatorBaselineSource {
  const AccountBaselineSource(this.snapshot);

  final AccountSnapshot? snapshot;

  @override
  MaterialBaseline? baselineFor(String operatorId) {
    final AccountOperatorProgress? progress = snapshot?.operators[operatorId];
    if (progress == null) return null;
    return MaterialBaseline(
      elite: progress.elite,
      level: progress.level,
      skillLevels: <String, int>{
        for (final AccountOperatorSkill skill in progress.skills)
          if (skill.unlock) skill.skillId: skill.effectiveLevel,
      },
      moduleStages: progress.moduleStages,
    );
  }
}

final accountBaselineSourceProvider = Provider<OperatorBaselineSource>((ref) {
  return AccountBaselineSource(ref.watch(accountSnapshotProvider));
});
