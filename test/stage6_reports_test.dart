import 'package:drift/native.dart';
import 'package:expense_manager/core/providers/finance_providers.dart';
import 'package:expense_manager/data/database/app_database.dart';
import 'package:expense_manager/data/repositories/drift_finance_repository.dart';
import 'package:expense_manager/features/reports/presentation/reports_screen.dart';
import 'package:expense_manager/features/reports/services/report_export_service.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Giai đoạn 6 - Kiểm tra Màn Báo cáo, fl_chart, Lọc thời gian và Xuất CSV/PDF', () {
    test('ReportExportService tạo đúng nội dung CSV và dữ liệu PDF hợp lệ từ bộ số chuẩn', () async {
      final db = AppDatabase(
        executor: NativeDatabase.memory(),
        seedOnCreate: true,
        seedReferenceDate: DateTime(2026, 11, 16),
      );
      final repo = DriftFinanceRepository(db);

      final transactions = await repo.getActiveTransactions();
      final accounts = await repo.getActiveAccounts();
      final categories = await repo.getActiveCategories();

      final accountMap = {for (final a in accounts) a.id: a};
      final categoryMap = {for (final c in categories) c.id: c};

      final start = DateTime(2026, 11, 1);
      final end = DateTime(2026, 11, 30);

      final csvText = ReportExportService.generateCsvContent(
        transactions: transactions,
        accountMap: accountMap,
        categoryMap: categoryMap,
        startDate: start,
        endDate: end,
      );

      expect(csvText.contains('18000000'), isTrue);
      expect(csvText.contains('6420000'), isTrue);
      expect(csvText.contains('64%'), isTrue);
      expect(csvText.contains('Ăn uống'), isTrue);

      final pdfBytes = await ReportExportService.generatePdfBytes(
        transactions: transactions,
        accountMap: accountMap,
        categoryMap: categoryMap,
        startDate: start,
        endDate: end,
      );

      expect(pdfBytes.isNotEmpty, isTrue);
      // Header PDF chuẩn bắt đầu bằng '%PDF' (0x25, 0x50, 0x44, 0x46)
      expect(String.fromCharCodes(pdfBytes.take(4)), '%PDF');

      await db.close();
    });

    testWidgets(
      'Màn Báo cáo hiển thị đúng Thu 18.000.000 ₫, Chi 6.420.000 ₫, Tiết kiệm 64%, PieChart, BarChart và lọc Tuần/Tháng/Năm',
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
            child: const MaterialApp(home: ReportsScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('18.000.000 ₫'), findsOneWidget);
        expect(find.text('6.420.000 ₫'), findsWidgets);
        expect(find.text('64%'), findsOneWidget);

        expect(find.byType(PieChart), findsOneWidget);

        await tester.scrollUntilVisible(
          find.byType(BarChart),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.byType(BarChart), findsOneWidget);

        // Cuộn lên lại đầu trang và chuyển sang lọc "Tuần" (16/11/2026 là Thứ Hai, tuần 16/11 - 22/11 thu = 0 -> hiển thị "—")
        await tester.scrollUntilVisible(
          find.text('Tuần'),
          -200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Tuần'));
        await tester.pumpAndSettle();

        expect(find.text('—'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
        await db.close();
      },
    );
  });
}
