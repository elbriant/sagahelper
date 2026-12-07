import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/core/account/account_module_labels.dart';

void main() {
  test('skips the ORIGINAL module and appends the stage to the suffix', () {
    final List<String> labels = accountModuleLabels(
      <String, int>{
        'uniequip_001_aak': 1,
        'uniequip_002_aak': 3,
        'uniequip_003_aak': 1,
      },
      <String, dynamic>{
        'uniequip_001_aak': <String, dynamic>{
          'typeName1': 'ORIGINAL',
          'typeName2': null,
        },
        'uniequip_002_aak': <String, dynamic>{
          'typeName1': 'GEE',
          'typeName2': 'X',
        },
        'uniequip_003_aak': <String, dynamic>{
          'typeName1': 'GEE',
          'typeName2': 'Y',
        },
      },
    );

    expect(labels, <String>['X3', 'Y1']);
  });

  test('ignores modules without stage, metadata or visible code', () {
    expect(
      accountModuleLabels(
        <String, int>{
          'uniequip_001_aak': 1,
          'uniequip_002_aak': 0,
          'uniequip_003_aak': 2,
        },
        <String, dynamic>{
          'uniequip_001_aak': <String, dynamic>{'typeName1': 'ORIGINAL'},
          'uniequip_003_aak': <String, dynamic>{
            'typeName1': '',
            'typeName2': '',
          },
        },
      ),
      isEmpty,
    );
    expect(accountModuleLabels(<String, int>{'x': 3}, null), isEmpty);
  });
}
