import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/components/operator_info_page/new_operator_badge.dart';

void main() {
  testWidgets('el chip muestra NEW', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: NewOperatorBadge()),
        ),
      ),
    );

    expect(find.text('NEW'), findsOneWidget);
  });
}
