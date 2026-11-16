import 'package:drift/native.dart';
import 'package:expense_manager/data/database/app_database.dart';
import 'package:expense_manager/data/database/seed_data.dart';
import 'package:expense_manager/data/repositories/drift_finance_repository.dart';
import 'package:expense_manager/domain/models/domain_models.dart';
import 'package:expense_manager/features/transactions/presentation/transaction_form_screen.dart';
import 'package:expense_manager/features/transactions/services/receipt_ocr_service.dart';
import 'package:expense_manager/features/transactions/services/recurring_transaction_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Giai đoạn 7 - Kiểm tra Giao dịch định kỳ và OCR Hóa đơn (Regex Tổng/Thành tiền)', () {
    test('RecurringTransactionService tự động tạo giao dịch khi đến hạn và nâng nextRunDate sang kỳ kế tiếp', () async {
      final refDate = DateTime(2026, 11, 16, 10, 0);
      final db = AppDatabase(
        executor: NativeDatabase.memory(),
        seedOnCreate: true,
        seedReferenceDate: refDate,
      );
      final repo = DriftFinanceRepository(db);

      await repo.saveRecurringRule(
        RecurringRuleModel(
          id: 'rec-test-001',
          type: TransactionType.expense,
          amount: 350000,
          accountId: SeedData.accountBankId,
          categoryId: SeedData.catBillsId,
          note: 'Cước Internet hàng tháng',
          frequency: RecurringFrequency.monthly,
          nextRunDate: DateTime(2026, 11, 15, 8, 0),
          createdAt: refDate,
          updatedAt: refDate,
        ),
      );

      final created = await RecurringTransactionService.processDueRules(
        repository: repo,
        now: refDate,
      );

      expect(created.length, 1);
      expect(created.first.amount, 350000);
      expect(created.first.recurringRuleId, 'rec-test-001');

      final rules = await repo.getActiveRecurringRules();
      expect(rules.first.nextRunDate.month, 12);
      expect(rules.first.nextRunDate.year, 2026);

      await db.close();
    });

    test('ReceiptOcrService dùng Regex tìm đúng số tiền từ dòng "Tổng / Thành tiền" và ngày hóa đơn', () {
      const sampleReceipt1 = '''
HIGHLANDS COFFEE
Ngày: 16/11/2026
Phin Sữa Đá: 39.000
Bánh Phô Mai: 29.000
Tổng cộng: 68.000 đ
Cảm ơn quý khách!
''';
      final parsed1 = ReceiptOcrService.parseReceiptText(sampleReceipt1);
      expect(parsed1.amount, 68000);
      expect(parsed1.date, DateTime(2026, 11, 16));
      expect(parsed1.suggestedNote, 'Hóa đơn: HIGHLANDS COFFEE');

      const sampleReceipt2 = '''
SIÊU THỊ WINMART
15-11-2026
Thịt heo: 120,000
Rau củ: 45,000
THÀNH TIỀN
165,000 VND
''';
      final parsed2 = ReceiptOcrService.parseReceiptText(sampleReceipt2);
      expect(parsed2.amount, 165000);
      expect(parsed2.date, DateTime(2026, 11, 15));
    });

    testWidgets(
      'Quét hóa đơn trên TransactionFormScreen điền sẵn số tiền và ghi chú vào form để người dùng xác nhận',
      (WidgetTester tester) async {
        final db = AppDatabase(
          executor: NativeDatabase.memory(),
          seedOnCreate: true,
          seedReferenceDate: DateTime(2026, 11, 16),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: const MaterialApp(home: TransactionFormScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // Bấm nút Quét hóa đơn
        await tester.tap(find.byKey(const Key('scan_receipt_button')));
        await tester.pumpAndSettle();

        // Chọn trích xuất văn bản hóa đơn OCR
        await tester.tap(find.byKey(const Key('ocr_paste_text_option')));
        await tester.pumpAndSettle();

        // Bấm Phân tích
        await tester.tap(find.byKey(const Key('parse_ocr_text_button')));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Tổng / Thành tiền tìm thấy: 280.000 ₫'),
          findsOneWidget,
        );

        // Bấm Điền sẵn vào form
        await tester.tap(find.byKey(const Key('apply_ocr_result_button')));
        await tester.pumpAndSettle();

        // Kiểm tra form đã được điền sẵn 280.000 ₫
        expect(find.text('280.000 ₫'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
        await db.close();
      },
    );
  });
}
