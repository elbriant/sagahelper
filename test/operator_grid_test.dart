import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/core/operator_grid.dart';
import 'package:sagahelper/models/config/types.dart';

void main() {
  test('operator tiles keep the canonical aspect ratio per display mode', () {
    expect(operatorTileAspectRatio(OperatorDisplayMode.portrait), 0.54);
    expect(operatorTileAspectRatio(OperatorDisplayMode.avatar), 1.0);
    expect(operatorTileAspectRatio(OperatorDisplayMode.splash), 3 / 4);
  });
}
