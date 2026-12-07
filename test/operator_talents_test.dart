import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/components/operator_info_page/operator_talents.dart';

void main() {
  test('hides talents whose candidates are all placeholders', () {
    expect(
      isOperatorTalentVisible(<String, dynamic>{
        'candidates': <Map<String, dynamic>>[
          <String, dynamic>{'isHideTalent': true, 'name': null},
        ],
      }),
      isFalse,
    );
  });

  test('keeps real talents even with a hidden internal variant', () {
    expect(
      isOperatorTalentVisible(<String, dynamic>{
        'candidates': <Map<String, dynamic>>[
          <String, dynamic>{'isHideTalent': false, 'name': 'Blood Bank'},
          <String, dynamic>{'isHideTalent': true, 'name': null},
        ],
      }),
      isTrue,
    );
  });

  test('hides malformed or empty talents', () {
    expect(isOperatorTalentVisible(null), isFalse);
    expect(isOperatorTalentVisible(<String, dynamic>{}), isFalse);
    expect(
      isOperatorTalentVisible(<String, dynamic>{
        'candidates': <dynamic>[],
      }),
      isFalse,
    );
  });

  test('hides empty placeholder candidates such as prefab -1', () {
    expect(
      isOperatorTalentVisible(<String, dynamic>{
        'candidates': <Map<String, dynamic>>[
          <String, dynamic>{
            'unlockCondition': <String, dynamic>{'phase': 'PHASE_0'},
            'prefabKey': '-1',
            'name': null,
            'description': null,
          },
        ],
      }),
      isFalse,
    );
  });

  test('tolerates malformed candidates without throwing', () {
    final Map<String, dynamic> talent = <String, dynamic>{
      'candidates': <dynamic>[
        null,
        'not a map',
        <String, dynamic>{
          'name': 'No unlock condition',
          'description': 'Still visible',
          'requiredPotentialRank': null,
        },
        <String, dynamic>{
          'name': 'Bad phase',
          'unlockCondition': <String, dynamic>{'phase': 'not-a-phase'},
          'requiredPotentialRank': '2',
        },
      ],
    };

    expect(isOperatorTalentVisible(talent), isTrue);
    final List<Map> candidates = talentCandidates(talent);
    expect(candidates, hasLength(2));
    expect(talentCandidateElite(candidates.first), 0);
    expect(talentCandidatePotential(candidates.first), 0);
    expect(talentCandidateElite(candidates.last), 0);
    expect(talentCandidatePotential(candidates.last), 2);
  });

  test('hides future E3 talents', () {
    expect(
      isOperatorTalentVisible(<String, dynamic>{
        'candidates': <Map<String, dynamic>>[
          <String, dynamic>{
            'unlockCondition': <String, dynamic>{'phase': 'PHASE_3'},
            'name': 'Future talent',
            'description': 'Not playable yet',
          },
        ],
      }),
      isFalse,
    );
  });
}
