import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/components/gamedata_status.dart';
import 'package:sagahelper/components/saga_busy.dart';
import 'package:sagahelper/components/saga_error.dart';
import 'package:sagahelper/components/shimmer.dart';
import 'package:sagahelper/components/shimmer_loading_mask.dart';
import 'package:sagahelper/components/skeleton/grid_skeleton.dart';
import 'package:sagahelper/models/errors.dart';

Widget _wrap(Widget child) {
  return MaterialApp(home: Scaffold(body: child));
}

void main() {
  group('SagaBusy', () {
    testWidgets('muestra el mensaje', (WidgetTester tester) async {
      await tester.pumpWidget(
        _wrap(
          const SagaBusy(message: 'Updating items...'),
        ),
      );

      expect(find.text('Updating items...'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
    });

    testWidgets('sin mensaje solo muestra el gif', (WidgetTester tester) async {
      await tester.pumpWidget(
        _wrap(
          const SagaBusy(),
        ),
      );

      expect(find.byType(Image), findsOneWidget);
    });
  });

  group('SagaError', () {
    testWidgets('usa el mensaje por defecto del FormatException', (WidgetTester tester) async {
      await tester.pumpWidget(
        _wrap(
          const SagaError(error: FormatException('Update gamedata')),
        ),
      );

      expect(find.text('Update gamedata'), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
    });

    testWidgets('el mensaje override gana y aparece el botón de reintento', (
      WidgetTester tester,
    ) async {
      int retries = 0;
      await tester.pumpWidget(
        _wrap(
          SagaError(
            message: 'Retry again later!',
            onRetry: () => retries++,
          ),
        ),
      );

      expect(find.text('Retry again later!'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      expect(retries, 1);
    });
  });

  group('GamedataStatusView', () {
    testWidgets('descargando muestra el saga con el mensaje', (WidgetTester tester) async {
      await tester.pumpWidget(
        _wrap(
          const GamedataStatusView(
            isDownloading: true,
            downloadingMessage: 'Updating gamedata...',
          ),
        ),
      );

      expect(find.text('Updating gamedata...'), findsOneWidget);
      expect(find.text('Retry again later!'), findsNothing);
    });

    testWidgets('con fallo real muestra el error y el reintento', (WidgetTester tester) async {
      int retries = 0;
      await tester.pumpWidget(
        _wrap(
          GamedataStatusView(
            isDownloading: false,
            onRetry: () => retries++,
          ),
        ),
      );

      expect(find.text('Retry again later!'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      expect(retries, 1);
    });
  });

  group('isMissingGamedataError', () {
    test('reconoce el error de gamedata ausente', () {
      expect(isMissingGamedataError(const FormatException(kMissingGamedataMessage)), isTrue);
      expect(isMissingGamedataError(const FormatException('otro')), isFalse);
      expect(isMissingGamedataError('Update gamedata'), isFalse);
      expect(isMissingGamedataError(null), isFalse);
    });
  });

  group('esqueletos de carga', () {
    testWidgets('el grid usa shimmer y no es interactivo', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: GridSkeleton(crossAxisCount: 4)),
        ),
      );

      expect(find.byType(Shimmer), findsOneWidget);
      expect(find.byType(ShimmerLoadingMask), findsOneWidget);
      expect(find.byType(IgnorePointer), findsWidgets);
      await tester.pump(const Duration(milliseconds: 300));
    });

    testWidgets('la lista usa shimmer', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: ListSkeleton()),
        ),
      );

      expect(find.byType(Shimmer), findsOneWidget);
      expect(find.byType(ShimmerLoadingMask), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 300));
    });
  });
}
