import 'package:drift/native.dart';
import 'package:expense_manager/core/localization/app_strings.dart';
import 'package:expense_manager/core/services/app_lock_service.dart';
import 'package:expense_manager/core/services/budget_notification_service.dart';
import 'package:expense_manager/data/database/app_database.dart';
import 'package:expense_manager/data/database/seed_data.dart';
import 'package:expense_manager/data/repositories/drift_finance_repository.dart';
import 'package:expense_manager/domain/models/domain_models.dart';
import 'package:expense_manager/domain/services/finance_calculator.dart';
import 'package:expense_manager/features/reports/services/report_export_service.dart';
import 'package:expense_manager/features/transactions/services/receipt_ocr_service.dart';
import 'package:expense_manager/features/transactions/services/recurring_transaction_service.dart';
import 'package:expense_manager/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Giai đoạn 1 - Kiểm thử 9 lỗi nghiệp vụ và trường hợp biên', () {
    test('1. Định kỳ hàng tháng kẹp về ngày cuối tháng và giữ anchorDay: 31/1 -> 28/2 (29/2 năm nhuận) -> 31/3', () {
      // Năm thường 2026: 31/1 -> 28/2 -> 31/3 -> 30/4 -> 31/5
      final jan31 = DateTime(2026, 1, 31, 9, 30);
      final feb28 = RecurringTransactionService.computeNextRunDate(
        jan31,
        RecurringFrequency.monthly,
        anchorDay: 31,
      );
      expect(feb28, DateTime(2026, 2, 28, 9, 30));

      final mar31 = RecurringTransactionService.computeNextRunDate(
        feb28,
        RecurringFrequency.monthly,
        anchorDay: 31,
      );
      expect(mar31, DateTime(2026, 3, 31, 9, 30));

      final apr30 = RecurringTransactionService.computeNextRunDate(
        mar31,
        RecurringFrequency.monthly,
        anchorDay: 31,
      );
      expect(apr30, DateTime(2026, 4, 30, 9, 30));

      // Năm nhuận 2028: 31/1 -> 29/2 -> 31/3
      final leapJan31 = DateTime(2028, 1, 31, 8, 0);
      final leapFeb29 = RecurringTransactionService.computeNextRunDate(
        leapJan31,
        RecurringFrequency.monthly,
        anchorDay: 31,
      );
      expect(leapFeb29, DateTime(2028, 2, 29, 8, 0));

      final leapMar31 = RecurringTransactionService.computeNextRunDate(
        leapFeb29,
        RecurringFrequency.monthly,
        anchorDay: 31,
      );
      expect(leapMar31, DateTime(2028, 3, 31, 8, 0));
    });

    test('2. Tạo lại ngân sách sau khi xóa mềm với cùng (category, tháng, năm) sẽ khôi phục bản ghi cũ và cập nhật hạn mức, không lỗi UNIQUE', () async {
      final refDate = DateTime(2026, 11, 16);
      final db = AppDatabase(
        executor: NativeDatabase.memory(),
        seedOnCreate: true,
        seedReferenceDate: refDate,
      );
      final repo = DriftFinanceRepository(db);

      // Xóa mềm ngân sách Ăn uống tháng 11/2026 (id: bud-food-001)
      await repo.softDeleteBudget('bud-food-001', now: refDate);
      var budgets = await repo.getBudgetsByMonth(11, 2026);
      expect(budgets.any((b) => b.categoryId == SeedData.catFoodId), isFalse);

      // Tạo lại ngân sách Ăn uống tháng 11/2026 với một ID mới
      await repo.saveBudget(
        BudgetModel(
          id: 'bud-food-new-id',
          categoryId: SeedData.catFoodId,
          amountLimit: 3500000,
          month: 11,
          year: 2026,
          createdAt: refDate,
          updatedAt: refDate,
        ),
      );

      budgets = await repo.getBudgetsByMonth(11, 2026);
      final foodBudgets = budgets
          .where((b) => b.categoryId == SeedData.catFoodId)
          .toList();
      expect(foodBudgets.length, 1);
      expect(foodBudgets.first.amountLimit, 3500000);
      expect(foodBudgets.first.deletedAt, isNull);

      await db.close();
    });

    test('3. Giao dịch chi/thu hoặc định kỳ gắn danh mục sai loại sẽ ném ArgumentError tiếng Việt', () async {
      final refDate = DateTime(2026, 11, 16);
      final db = AppDatabase(
        executor: NativeDatabase.memory(),
        seedOnCreate: true,
        seedReferenceDate: refDate,
      );
      final repo = DriftFinanceRepository(db);

      // Chi tiêu nhưng gắn danh mục Lương (Thu nhập)
      await expectLater(
        () => repo.saveTransaction(
          TransactionModel(
            id: 'tx-wrong-cat-1',
            type: TransactionType.expense,
            amount: 100000,
            accountId: SeedData.accountCashId,
            categoryId: SeedData.catSalaryId,
            transactionDate: refDate,
            createdAt: refDate,
            updatedAt: refDate,
          ),
        ),
        throwsA(isA<ArgumentError>()),
      );

      // Thu nhập nhưng gắn danh mục Ăn uống (Chi tiêu)
      await expectLater(
        () => repo.saveTransaction(
          TransactionModel(
            id: 'tx-wrong-cat-2',
            type: TransactionType.income,
            amount: 100000,
            accountId: SeedData.accountCashId,
            categoryId: SeedData.catFoodId,
            transactionDate: refDate,
            createdAt: refDate,
            updatedAt: refDate,
          ),
        ),
        throwsA(isA<ArgumentError>()),
      );

      // Giao dịch định kỳ Chi tiêu nhưng gắn danh mục Lương (Thu nhập)
      await expectLater(
        () => repo.saveRecurringRule(
          RecurringRuleModel(
            id: 'rec-wrong-cat',
            type: TransactionType.expense,
            amount: 200000,
            accountId: SeedData.accountCashId,
            categoryId: SeedData.catSalaryId,
            frequency: RecurringFrequency.monthly,
            nextRunDate: refDate,
            createdAt: refDate,
            updatedAt: refDate,
          ),
        ),
        throwsA(isA<ArgumentError>()),
      );

      await db.close();
    });

    test('4. Giao dịch định kỳ: nếu ví hoặc danh mục đã archive/xóa thì KHÔNG sinh giao dịch, tự đặt isActive = false', () async {
      final refDate = DateTime(2026, 11, 16, 10, 0);
      final db = AppDatabase(
        executor: NativeDatabase.memory(),
        seedOnCreate: true,
        seedReferenceDate: refDate,
      );
      final repo = DriftFinanceRepository(db);

      await repo.saveRecurringRule(
        RecurringRuleModel(
          id: 'rec-archived-acc',
          type: TransactionType.expense,
          amount: 500000,
          accountId: SeedData.accountCashId,
          categoryId: SeedData.catFoodId,
          note: 'Định kỳ từ ví đã lưu trữ',
          frequency: RecurringFrequency.monthly,
          nextRunDate: DateTime(2026, 11, 15, 8, 0),
          createdAt: refDate,
          updatedAt: refDate,
        ),
      );

      // Lưu trữ ví Tiền mặt (do ví đã có giao dịch)
      await repo.deleteOrArchiveAccount(SeedData.accountCashId, now: refDate);

      final created = await RecurringTransactionService.processDueRules(
        repository: repo,
        now: refDate,
      );
      expect(created, isEmpty);

      // Quy tắc phải tự chuyển sang isActive = false
      final allRules = await db.recurringRulesDao.watchActiveRules().first;
      final updatedRule = allRules.firstWhere(
        (r) => r.id == 'rec-archived-acc',
      );
      expect(updatedRule.isActive, isFalse);

      await db.close();
    });

    test('5. Thông báo ngân sách: đặt lại cờ notified80 khi tỷ lệ < 80%, notified100 khi < 100%', () async {
      final refDate = DateTime(2026, 11, 16);
      final db = AppDatabase(
        executor: NativeDatabase.memory(),
        seedOnCreate: true,
        seedReferenceDate: refDate,
      );
      final repo = DriftFinanceRepository(db);
      final notifService = BudgetNotificationService();

      // Lần 1: Giải trí (128% -> notified80=true, notified100=true)
      await notifService.checkAndNotifyBudgets(
        repository: repo,
        month: 11,
        year: 2026,
      );
      var budgets = await repo.getBudgetsByMonth(11, 2026);
      var entBudget = budgets.firstWhere(
        (b) => b.categoryId == SeedData.catEntertainmentId,
      );
      expect(entBudget.notified80, isTrue);
      expect(entBudget.notified100, isTrue);

      // Tăng hạn mức Giải trí lên 1.500.000 (1.284.000 / 1.500.000 = 85.6% -> >=80% nhưng <100%)
      await repo.saveBudget(
        BudgetModel(
          id: entBudget.id,
          categoryId: entBudget.categoryId,
          amountLimit: 1500000,
          month: 11,
          year: 2026,
          notified80: entBudget.notified80,
          notified100: entBudget.notified100,
          createdAt: entBudget.createdAt,
          updatedAt: refDate,
        ),
      );
      await notifService.checkAndNotifyBudgets(
        repository: repo,
        month: 11,
        year: 2026,
      );
      budgets = await repo.getBudgetsByMonth(11, 2026);
      entBudget = budgets.firstWhere(
        (b) => b.categoryId == SeedData.catEntertainmentId,
      );
      expect(entBudget.notified80, isTrue);
      expect(entBudget.notified100, isFalse);

      // Tăng hạn mức Giải trí lên 2.000.000 (1.284.000 / 2.000.000 = 64.2% -> <80%)
      await repo.saveBudget(
        BudgetModel(
          id: entBudget.id,
          categoryId: entBudget.categoryId,
          amountLimit: 2000000,
          month: 11,
          year: 2026,
          notified80: entBudget.notified80,
          notified100: entBudget.notified100,
          createdAt: entBudget.createdAt,
          updatedAt: refDate,
        ),
      );
      await notifService.checkAndNotifyBudgets(
        repository: repo,
        month: 11,
        year: 2026,
      );
      budgets = await repo.getBudgetsByMonth(11, 2026);
      entBudget = budgets.firstWhere(
        (b) => b.categoryId == SeedData.catEntertainmentId,
      );
      expect(entBudget.notified80, isFalse);
      expect(entBudget.notified100, isFalse);

      await db.close();
    });

    test('6. OCR: ưu tiên dòng "tổng cộng / tổng thanh toán / total" CUỐI CÙNG; nhánh dự phòng bỏ qua SĐT (bắt đầu bằng 0) và MST (>= 10 chữ số) trên 4 mẫu hóa đơn', () {
      // Mẫu 1: Có nhiều dòng Tổng (Tổng tiền hàng -> Giảm giá -> Tổng thanh toán ở cuối)
      const receipt1 = '''
SIÊU THỊ MINI
Ngày: 16/11/2026
Tổng tiền hàng: 350.000
Chiết khấu: 30.000
Tổng thanh toán: 320.000 đ
''';
      expect(ReceiptOcrService.parseReceiptText(receipt1).amount, 320000);

      // Mẫu 2: Hóa đơn tiếng Anh có Subtotal và Total ở cuối
      const receipt2 = '''
COFFEE HOUSE
15/11/2026
Total items: 250,000
Discount: 25,000
GRAND TOTAL: 225,000 VND
''';
      expect(ReceiptOcrService.parseReceiptText(receipt2).amount, 225000);

      // Mẫu 3: Không có từ khóa Tổng, có số điện thoại (0901234567) và mã số thuế 10 chữ số (0102345678, 1234567890)
      const receipt3 = '''
CỬA HÀNG TIỆN LỢI
MST: 1234567890
SĐT: 0901234567
Bánh ngọt 45.000
Nước cam 55.000
95.000
''';
      expect(ReceiptOcrService.parseReceiptText(receipt3).amount, 95000);

      // Mẫu 4: Số tiền nằm ở dòng kế tiếp sau dòng "TỔNG CỘNG" cuối cùng
      const receipt4 = '''
NHÀ SÁCH FAHASA
Ngày 10-11-2026
Tạm tính: 180.000
TỔNG CỘNG
165.000 VND
''';
      expect(ReceiptOcrService.parseReceiptText(receipt4).amount, 165000);
    });

    testWidgets(
      '7. Màn khóa app dùng AppStrings (vi/en) và tự khóa lại khi app vào nền (AppLifecycleState.paused)',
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
              appLockServiceProvider.overrideWithValue(
                AppLockService(overrideAuthenticator: () async => true),
              ),
            ],
            child: const ExpenseManagerApp(),
          ),
        );
        await tester.pumpAndSettle();

        final container = ProviderScope.containerOf(
          tester.element(find.byType(ExpenseManagerApp)),
        );

        // Bật khóa app (nhưng đang mở khóa)
        container.read(appLockProvider.notifier).setEnabled(true);
        await tester.pumpAndSettle();
        expect(container.read(appLockProvider).isLocked, isFalse);

        // Giả lập app vào nền (paused) -> tự động khóa lại, khi quay lại (resumed) hiện màn khóa
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        expect(container.read(appLockProvider).isLocked, isTrue);

        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();

        expect(
          find.text(AppStrings.appLockedTitle(const Locale('vi', 'VN'))),
          findsOneWidget,
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
        await db.close();
      },
    );

    test('8. CSV bắt đầu bằng BOM UTF-8 (\\uFEFF) để Excel hiển thị đúng tiếng Việt', () async {
      final db = AppDatabase(
        executor: NativeDatabase.memory(),
        seedOnCreate: true,
        seedReferenceDate: DateTime(2026, 11, 16),
      );
      final repo = DriftFinanceRepository(db);
      final transactions = await repo.getActiveTransactions();
      final accounts = await repo.getActiveAccounts();
      final categories = await repo.getActiveCategories();

      final csvContent = ReportExportService.generateCsvContent(
        transactions: transactions,
        accountMap: {for (final a in accounts) a.id: a},
        categoryMap: {for (final c in categories) c.id: c},
        startDate: DateTime(2026, 11, 1),
        endDate: DateTime(2026, 11, 30),
      );

      expect(csvContent.startsWith('\uFEFF'), isTrue);
      await db.close();
    });

    test('9. Test biên: thu = 0, chuyển khoản làm ví âm, sửa giao dịch sang tháng khác cập nhật đúng ngân sách cả hai tháng', () async {
      final refDate = DateTime(2026, 11, 16);
      final db = AppDatabase(
        executor: NativeDatabase.memory(),
        seedOnCreate: true,
        seedReferenceDate: refDate,
      );
      final repo = DriftFinanceRepository(db);

      // 9a. Thu = 0 -> tiết kiệm "—"
      final zeroSavings = FinanceCalculator.calculateSavingsRate(
        totalIncome: 0,
        totalExpense: 500000,
      );
      expect(zeroSavings.displayText, '—');
      expect(zeroSavings.percentage, isNull);

      // 9b. Chuyển khoản vượt số dư ví Tiền mặt (1.200.000) -> cảnh báo âm
      final accounts = await repo.getActiveAccounts();
      var transactions = await repo.getActiveTransactions();
      final cashAcc = accounts.firstWhere(
        (a) => a.id == SeedData.accountCashId,
      );
      expect(
        FinanceCalculator.willCauseNegativeBalance(
          account: cashAcc,
          existingTransactions: transactions,
          spendAmount: 1300000,
        ),
        isTrue,
      );

      // 9c. Sửa giao dịch Ăn uống (tx-exp-001: 2.568.000) từ tháng 11/2026 sang tháng 10/2026
      // Tạo thêm ngân sách Ăn uống cho tháng 10/2026 (3.000.000)
      await repo.saveBudget(
        BudgetModel(
          id: 'bud-food-oct-2026',
          categoryId: SeedData.catFoodId,
          amountLimit: 3000000,
          month: 10,
          year: 2026,
          createdAt: refDate,
          updatedAt: refDate,
        ),
      );

      final foodTx = transactions.firstWhere((t) => t.id == 'tx-exp-001');
      await repo.saveTransaction(
        TransactionModel(
          id: foodTx.id,
          type: foodTx.type,
          amount: foodTx.amount,
          accountId: foodTx.accountId,
          categoryId: foodTx.categoryId,
          transactionDate: DateTime(2026, 10, 20, 12, 0),
          note: foodTx.note,
          createdAt: foodTx.createdAt,
          updatedAt: refDate,
        ),
      );

      transactions = await repo.getActiveTransactions();
      final novBudgets = await repo.getBudgetsByMonth(11, 2026);
      final octBudgets = await repo.getBudgetsByMonth(10, 2026);

      final novSummary = FinanceCalculator.calculateMonthlyBudgetSummary(
        budgets: novBudgets,
        transactions: transactions,
        month: 11,
        year: 2026,
      );
      final octSummary = FinanceCalculator.calculateMonthlyBudgetSummary(
        budgets: octBudgets,
        transactions: transactions,
        month: 10,
        year: 2026,
      );

      // Tháng 11 giảm 2.568.000 -> còn chi 3.852.000, còn lại 4.148.000
      expect(novSummary.totalSpent, 3852000);
      expect(novSummary.totalRemaining, 4148000);

      // Tháng 10 tăng 2.568.000 -> chi 2.568.000, còn lại 432.000
      expect(octSummary.totalSpent, 2568000);
      expect(octSummary.totalRemaining, 432000);

      await db.close();
    });
  });
}
