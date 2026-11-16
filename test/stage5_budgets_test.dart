import 'package:drift/native.dart';
import 'package:expense_manager/core/providers/finance_providers.dart';
import 'package:expense_manager/core/services/budget_notification_service.dart';
import 'package:expense_manager/data/database/app_database.dart';
import 'package:expense_manager/data/database/seed_data.dart';
import 'package:expense_manager/data/repositories/drift_finance_repository.dart';
import 'package:expense_manager/features/budgets/presentation/budgets_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Giai đoạn 5 - Kiểm tra Màn Ngân sách, Dự báo, Tiến độ và Thông báo 80%/100%', () {
    test('BudgetNotificationService phát đúng thông báo cục bộ ở ngưỡng 80% và 100% và không gửi lặp lại', () async {
      final db = AppDatabase(
        executor: NativeDatabase.memory(),
        seedOnCreate: true,
        seedReferenceDate: DateTime(2026, 11, 16),
      );
      final repo = DriftFinanceRepository(db);
      final notifService = BudgetNotificationService();

      final firstRun = await notifService.checkAndNotifyBudgets(
        repository: repo,
        month: 11,
        year: 2026,
      );

      expect(firstRun.length, 3);
      expect(
        firstRun.any((e) => e.categoryName == 'Ăn uống' && e.threshold == 80),
        isTrue,
      );
      expect(
        firstRun.any((e) => e.categoryName == 'Di chuyển' && e.threshold == 80),
        isTrue,
      );
      expect(
        firstRun.any((e) => e.categoryName == 'Giải trí' && e.threshold == 100),
        isTrue,
      );

      final secondRun = await notifService.checkAndNotifyBudgets(
        repository: repo,
        month: 11,
        year: 2026,
      );
      expect(secondRun, isEmpty);
      await db.close();
    });

    testWidgets(
      'Màn Ngân sách hiển thị đúng còn lại 1.580.000 ₫, dự báo ngày 16 chạm ngày 20, thanh tiến độ giới hạn 100% nhưng hiện Vượt 284.000 ₫',
      (WidgetTester tester) async {
        final db = AppDatabase(
          executor: NativeDatabase.memory(),
          seedOnCreate: true,
          seedReferenceDate: DateTime(2026, 11, 16),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              currentReferenceDateProvider.overrideWithValue(
                DateTime(2026, 11, 16),
              ),
            ],
            child: const MaterialApp(home: BudgetsScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('budget_remaining_text')), findsOneWidget);
        expect(find.text('1.580.000 ₫'), findsOneWidget);

        expect(find.byKey(const Key('budget_forecast_card')), findsOneWidget);
        expect(find.textContaining('vào ngày 20'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Vượt 284.000 ₫'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        expect(find.text('Vượt 284.000 ₫'), findsOneWidget);
        final entBar = tester.widget<LinearProgressIndicator>(
          find.byKey(
            const Key('budget_progress_bar_${SeedData.catEntertainmentId}'),
          ),
        );
        expect(entBar.value, 1.0);

        await tester.scrollUntilVisible(
          find.byKey(const Key('budget_card_${SeedData.catFoodId}')),
          -200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('budget_card_${SeedData.catFoodId}')),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('budget_limit_input')),
          '4000000',
        );
        await tester.tap(find.byKey(const Key('save_budget_button')));
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.byKey(const Key('budget_remaining_text')),
          -200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        expect(find.text('2.580.000 ₫'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
        await db.close();
      },
    );

    testWidgets(
      'Ẩn thẻ dự báo vượt ngân sách khi mới qua dưới 4 ngày trong tháng',
      (WidgetTester tester) async {
        final db = AppDatabase(
          executor: NativeDatabase.memory(),
          seedOnCreate: true,
          seedReferenceDate: DateTime(2026, 11, 2),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              currentReferenceDateProvider.overrideWithValue(
                DateTime(2026, 11, 2),
              ),
            ],
            child: const MaterialApp(home: BudgetsScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('budget_forecast_card')), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
        await db.close();
      },
    );
  });
}
