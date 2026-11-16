import 'package:drift/native.dart';
import 'package:expense_manager/core/providers/finance_providers.dart';
import 'package:expense_manager/core/theme/app_theme.dart';
import 'package:expense_manager/data/database/app_database.dart';
import 'package:expense_manager/features/overview/presentation/overview_screen.dart';
import 'package:expense_manager/features/reports/presentation/reports_screen.dart';
import 'package:expense_manager/features/transactions/presentation/transaction_form_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Widget buildTestApp({
    required AppDatabase db,
    required Widget child,
    Brightness brightness = Brightness.light,
  }) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        currentReferenceDateProvider.overrideWithValue(DateTime(2026, 11, 16)),
      ],
      child: MaterialApp(
        theme: brightness == Brightness.light
            ? AppTheme.lightTheme
            : AppTheme.darkTheme,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 640),
            textScaler: TextScaler.linear(1.3),
            disableAnimations: true,
          ),
          child: child,
        ),
      ),
    );
  }

  Future<void> teardownDb(WidgetTester tester, AppDatabase db) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    await db.close();
  }

  group('Giai đoạn 10 - Kiểm tra UI/UX, Tiếp cận 360x640 & textScale 1.3', () {
    testWidgets(
      'OverviewScreen không tràn layout ở 360x640, textScaler 1.3 (Light)',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final db = AppDatabase(
          executor: NativeDatabase.memory(),
          seedOnCreate: true,
          seedReferenceDate: DateTime(2026, 11, 16),
        );

        await tester.pumpWidget(
          buildTestApp(db: db, child: const OverviewScreen()),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(OverviewScreen), findsOneWidget);

        await teardownDb(tester, db);
      },
    );

    testWidgets(
      'TransactionFormScreen không tràn ở 360x640, textScaler 1.3 và nút Lưu bật khi có số tiền',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final db = AppDatabase(
          executor: NativeDatabase.memory(),
          seedOnCreate: true,
          seedReferenceDate: DateTime(2026, 11, 16),
        );

        await tester.pumpWidget(
          buildTestApp(
            db: db,
            brightness: Brightness.dark,
            child: const TransactionFormScreen(),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        await tester.tap(find.text('5'));
        await tester.pump();
        await tester.tap(find.text('000'));
        await tester.pump();

        final saveFinder = find.byKey(const Key('save_transaction_button'));
        await tester.scrollUntilVisible(
          saveFinder,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(saveFinder, findsOneWidget);

        final updatedButton = tester.widget<FilledButton>(saveFinder);
        expect(updatedButton.onPressed, isNotNull);
        expect(tester.takeException(), isNull);

        await teardownDb(tester, db);
      },
    );

    testWidgets(
      'ReportsScreen không tràn ở 360x640 và nút chuyển kỳ cập nhật kỳ hiển thị',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final db = AppDatabase(
          executor: NativeDatabase.memory(),
          seedOnCreate: true,
          seedReferenceDate: DateTime(2026, 11, 16),
        );

        await tester.pumpWidget(
          buildTestApp(db: db, child: const ReportsScreen()),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.textContaining('11/2026'), findsWidgets);

        final prevFinder = find.byKey(const Key('report_prev_period_button'));
        expect(prevFinder, findsOneWidget);
        await tester.tap(prevFinder);
        await tester.pumpAndSettle();

        expect(find.textContaining('10/2026'), findsWidgets);
        expect(tester.takeException(), isNull);

        await teardownDb(tester, db);
      },
    );
  });
}
