import 'package:drift/native.dart';
import 'package:expense_manager/data/database/app_database.dart';
import 'package:expense_manager/data/database/seed_data.dart';
import 'package:expense_manager/data/repositories/drift_finance_repository.dart';
import 'package:expense_manager/domain/models/domain_models.dart';
import 'package:expense_manager/domain/services/finance_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late DriftFinanceRepository repository;
  final refDate = DateTime(2026, 11, 16);

  setUp(() {
    db = AppDatabase(
      executor: NativeDatabase.memory(),
      seedOnCreate: true,
      seedReferenceDate: refDate,
    );
    repository = DriftFinanceRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('Giai đoạn 2 - Kiểm tra Domain, Bộ số chuẩn và Quy tắc nghiệp vụ', () {
    test('1. Số dư từng ví (1.200.000 + 15.450.000 + 8.200.000 = 24.850.000) và Thu/Chi tháng khớp bộ số chuẩn', () async {
      final accounts = await repository.getActiveAccounts();
      final transactions = await repository.getActiveTransactions();

      final cashAccount = accounts.firstWhere(
        (a) => a.id == SeedData.accountCashId,
      );
      final bankAccount = accounts.firstWhere(
        (a) => a.id == SeedData.accountBankId,
      );
      final ewalletAccount = accounts.firstWhere(
        (a) => a.id == SeedData.accountEwalletId,
      );

      final cashBalance = FinanceCalculator.calculateAccountBalance(
        account: cashAccount,
        transactions: transactions,
      );
      final bankBalance = FinanceCalculator.calculateAccountBalance(
        account: bankAccount,
        transactions: transactions,
      );
      final ewalletBalance = FinanceCalculator.calculateAccountBalance(
        account: ewalletAccount,
        transactions: transactions,
      );

      expect(cashBalance, 1200000);
      expect(bankBalance, 15450000);
      expect(ewalletBalance, 8200000);

      final totalBalance = FinanceCalculator.calculateTotalBalance(
        accounts: accounts,
        transactions: transactions,
      );
      expect(totalBalance, 24850000);

      final monthlyIncome = FinanceCalculator.calculateMonthlyIncome(
        transactions: transactions,
        month: 11,
        year: 2026,
      );
      final monthlyExpense = FinanceCalculator.calculateMonthlyExpense(
        transactions: transactions,
        month: 11,
        year: 2026,
      );
      expect(monthlyIncome, 18000000);
      expect(monthlyExpense, 6420000);

      final byCategory = FinanceCalculator.calculateExpenseByCategory(
        transactions: transactions,
        month: 11,
        year: 2026,
      );
      expect(byCategory[SeedData.catFoodId], 2568000);
      expect(byCategory[SeedData.catTransportId], 1605000);
      expect(byCategory[SeedData.catEntertainmentId], 1284000);
      expect(byCategory[SeedData.catBillsId], 963000);
    });

    test('2. Ngân sách 3.000.000 / 2.000.000 / 1.000.000 / 2.000.000 -> còn lại 1.580.000, cảnh báo vàng >=80%, đỏ >=100%, thanh tiến độ giới hạn 100%', () async {
      final budgets = await repository.getBudgetsByMonth(11, 2026);
      final transactions = await repository.getActiveTransactions();

      final summary = FinanceCalculator.calculateMonthlyBudgetSummary(
        budgets: budgets,
        transactions: transactions,
        month: 11,
        year: 2026,
      );

      expect(summary.totalLimit, 8000000);
      expect(summary.totalSpent, 6420000);
      expect(summary.totalRemaining, 1580000);

      // Ăn uống: 2.568.000 / 3.000.000 (85.6% -> vàng)
      final foodBudget = budgets.firstWhere(
        (b) => b.categoryId == SeedData.catFoodId,
      );
      final foodProgress = FinanceCalculator.calculateCategoryBudgetProgress(
        budget: foodBudget,
        transactions: transactions,
      );
      expect(foodProgress.spentAmount, 2568000);
      expect(foodProgress.remainingAmount, 432000);
      expect(foodProgress.overrunAmount, 0);
      expect(foodProgress.alertLevel, BudgetAlertLevel.warning80);

      // Di chuyển: 1.605.000 / 2.000.000 (80.25% -> vàng)
      final transportBudget = budgets.firstWhere(
        (b) => b.categoryId == SeedData.catTransportId,
      );
      final transportProgress =
          FinanceCalculator.calculateCategoryBudgetProgress(
            budget: transportBudget,
            transactions: transactions,
          );
      expect(transportProgress.spentAmount, 1605000);
      expect(transportProgress.remainingAmount, 395000);
      expect(transportProgress.alertLevel, BudgetAlertLevel.warning80);

      // Giải trí: 1.284.000 / 1.000.000 (128.4% -> đỏ, thanh tiến độ giới hạn 1.0, vượt 284.000)
      final entBudget = budgets.firstWhere(
        (b) => b.categoryId == SeedData.catEntertainmentId,
      );
      final entProgress = FinanceCalculator.calculateCategoryBudgetProgress(
        budget: entBudget,
        transactions: transactions,
      );
      expect(entProgress.spentAmount, 1284000);
      expect(entProgress.overrunAmount, 284000);
      expect(entProgress.remainingAmount, -284000);
      expect(entProgress.progressBarValue, 1.0);
      expect(entProgress.alertLevel, BudgetAlertLevel.danger100);

      // Hóa đơn: 963.000 / 2.000.000 (48.15% -> bình thường)
      final billsBudget = budgets.firstWhere(
        (b) => b.categoryId == SeedData.catBillsId,
      );
      final billsProgress = FinanceCalculator.calculateCategoryBudgetProgress(
        budget: billsBudget,
        transactions: transactions,
      );
      expect(billsProgress.spentAmount, 963000);
      expect(billsProgress.remainingAmount, 1037000);
      expect(billsProgress.alertLevel, BudgetAlertLevel.normal);
    });

    test('3. Tỷ lệ tiết kiệm: thu 18.000.000, chi 6.420.000 -> tiết kiệm 64%; khi thu = 0 hiển thị "—"', () {
      final savings = FinanceCalculator.calculateSavingsRate(
        totalIncome: 18000000,
        totalExpense: 6420000,
      );
      expect(savings.netSavings, 11580000);
      expect(savings.percentage, 64);
      expect(savings.displayText, '64%');

      final zeroIncomeSavings = FinanceCalculator.calculateSavingsRate(
        totalIncome: 0,
        totalExpense: 6420000,
      );
      expect(zeroIncomeSavings.percentage, isNull);
      expect(zeroIncomeSavings.displayText, '—');
    });

    test('4. Dự báo ngân sách tại ngày 16 (đã chi 6.420.000 / hạn mức 8.000.000) chạm 8.000.000 vào ngày 20; ẩn khi dưới 4 ngày', () {
      final forecastDay16 = FinanceCalculator.calculateBudgetForecast(
        spentSoFar: 6420000,
        budgetLimit: 8000000,
        daysElapsed: 16,
        daysInMonth: 30,
      );
      expect(forecastDay16.isVisible, isTrue);
      expect(forecastDay16.willExceedBudget, isTrue);
      expect(forecastDay16.projectedTotalSpend, 12037500);
      expect(forecastDay16.estimatedReachLimitDay, 20);

      final forecastDay3 = FinanceCalculator.calculateBudgetForecast(
        spentSoFar: 1200000,
        budgetLimit: 8000000,
        daysElapsed: 3,
        daysInMonth: 30,
      );
      expect(forecastDay3.isVisible, isFalse);
    });

    test('5. Chuyển khoản: ví nguồn != ví đích, không có danh mục, không tính vào thu/chi, cập nhật đúng số dư 2 ví', () async {
      // Kiểm tra validate chặn ví nguồn == ví đích hoặc gắn danh mục
      expect(
        FinanceCalculator.validateTransaction(
          type: TransactionType.transfer,
          amount: 500000,
          accountId: SeedData.accountBankId,
          toAccountId: SeedData.accountBankId,
          transactionDate: refDate,
        ),
        isNotNull,
      );
      expect(
        FinanceCalculator.validateTransaction(
          type: TransactionType.transfer,
          amount: 500000,
          accountId: SeedData.accountBankId,
          toAccountId: SeedData.accountCashId,
          categoryId: SeedData.catFoodId,
          transactionDate: refDate,
        ),
        isNotNull,
      );

      // Thực hiện chuyển 500.000 từ Ngân hàng sang Tiền mặt
      await repository.saveTransaction(
        TransactionModel(
          id: 'tx-transfer-001',
          type: TransactionType.transfer,
          amount: 500000,
          accountId: SeedData.accountBankId,
          toAccountId: SeedData.accountCashId,
          transactionDate: refDate,
          createdAt: refDate,
          updatedAt: refDate,
        ),
      );

      final accounts = await repository.getActiveAccounts();
      final transactions = await repository.getActiveTransactions();

      final cashAccount = accounts.firstWhere(
        (a) => a.id == SeedData.accountCashId,
      );
      final bankAccount = accounts.firstWhere(
        (a) => a.id == SeedData.accountBankId,
      );

      expect(
        FinanceCalculator.calculateAccountBalance(
          account: cashAccount,
          transactions: transactions,
        ),
        1700000, // 1.200.000 + 500.000
      );
      expect(
        FinanceCalculator.calculateAccountBalance(
          account: bankAccount,
          transactions: transactions,
        ),
        14950000, // 15.450.000 - 500.000
      );

      // Tổng tài sản, tổng thu và tổng chi KHÔNG ĐỔI
      expect(
        FinanceCalculator.calculateTotalBalance(
          accounts: accounts,
          transactions: transactions,
        ),
        24850000,
      );
      expect(
        FinanceCalculator.calculateMonthlyIncome(
          transactions: transactions,
          month: 11,
          year: 2026,
        ),
        18000000,
      );
      expect(
        FinanceCalculator.calculateMonthlyExpense(
          transactions: transactions,
          month: 11,
          year: 2026,
        ),
        6420000,
      );
    });

    test('6. Cảnh báo khi chi làm số dư ví âm (trừ ví loại thẻ tín dụng) & cập nhật ngay khi sửa/xóa giao dịch', () async {
      final accounts = await repository.getActiveAccounts();
      var transactions = await repository.getActiveTransactions();
      final cashAccount = accounts.firstWhere(
        (a) => a.id == SeedData.accountCashId,
      );

      // Tiền mặt đang có 1.200.000 -> chi 1.500.000 sẽ cảnh báo âm
      expect(
        FinanceCalculator.willCauseNegativeBalance(
          account: cashAccount,
          existingTransactions: transactions,
          spendAmount: 1500000,
        ),
        isTrue,
      );

      // Thẻ tín dụng chi vượt số dư không cảnh báo
      final creditAccount = AccountModel(
        id: 'acc-credit-test',
        name: 'Thẻ tín dụng VIB',
        type: AccountType.credit,
        initialBalance: 0,
        colorValue: 0xFF1D4ED8,
        iconCode: 0xe19f,
        createdAt: refDate,
        updatedAt: refDate,
      );
      expect(
        FinanceCalculator.willCauseNegativeBalance(
          account: creditAccount,
          existingTransactions: transactions,
          spendAmount: 5000000,
        ),
        isFalse,
      );

      // Xóa mềm giao dịch Ăn uống 2.568.000 -> số dư Tiền mặt tăng lên 3.768.000 và ngân sách còn lại tăng lên 4.148.000 ngay
      await repository.softDeleteTransaction('tx-exp-001', now: refDate);
      transactions = await repository.getActiveTransactions();
      final budgets = await repository.getBudgetsByMonth(11, 2026);

      expect(
        FinanceCalculator.calculateAccountBalance(
          account: cashAccount,
          transactions: transactions,
        ),
        3768000,
      );
      final budgetSummary = FinanceCalculator.calculateMonthlyBudgetSummary(
        budgets: budgets,
        transactions: transactions,
        month: 11,
        year: 2026,
      );
      expect(budgetSummary.totalSpent, 3852000);
      expect(budgetSummary.totalRemaining, 4148000);
    });
  });
}
