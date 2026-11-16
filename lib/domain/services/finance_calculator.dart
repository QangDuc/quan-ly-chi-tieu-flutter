import '../models/domain_models.dart';

/// Bộ hàm thuần (Pure Functions) duy nhất dùng chung cho toàn bộ ứng dụng.
/// Đảm bảo mọi số dư, thu/chi, ngân sách, dự báo, tỷ lệ tiết kiệm luôn đồng nhất.
class FinanceCalculator {
  FinanceCalculator._();

  /// Kiểm tra tính hợp lệ của một giao dịch theo đúng quy tắc nghiệp vụ.
  /// Trả về thông báo lỗi tiếng Việt nếu không hợp lệ, hoặc `null` nếu hợp lệ.
  static String? validateTransaction({
    required TransactionType type,
    required int amount,
    required String accountId,
    String? toAccountId,
    String? categoryId,
    DateTime? transactionDate,
  }) {
    if (amount <= 0) {
      return 'Số tiền giao dịch phải lớn hơn 0';
    }
    if (accountId.trim().isEmpty) {
      return 'Vui lòng chọn ví giao dịch';
    }
    if (transactionDate == null) {
      return 'Ngày giao dịch là bắt buộc';
    }
    if (type == TransactionType.transfer) {
      if (toAccountId == null || toAccountId.trim().isEmpty) {
        return 'Vui lòng chọn ví đích khi chuyển khoản';
      }
      if (accountId == toAccountId) {
        return 'Ví nguồn và ví đích không được trùng nhau';
      }
      if (categoryId != null) {
        return 'Giao dịch chuyển khoản không được gắn danh mục';
      }
    } else {
      if (categoryId == null || categoryId.trim().isEmpty) {
        return 'Vui lòng chọn danh mục thu/chi';
      }
    }
    return null;
  }

  /// Tính số dư của 1 ví:
  /// Số dư = initialBalance + thu - chi + chuyển vào - chuyển ra (bỏ qua bản ghi xóa mềm).
  static int calculateAccountBalance({
    required AccountModel account,
    required Iterable<TransactionModel> transactions,
  }) {
    var balance = account.initialBalance;

    for (final tx in transactions) {
      if (tx.isDeleted) continue;

      switch (tx.type) {
        case TransactionType.income:
          if (tx.accountId == account.id) {
            balance += tx.amount;
          }
        case TransactionType.expense:
          if (tx.accountId == account.id) {
            balance -= tx.amount;
          }
        case TransactionType.transfer:
          if (tx.accountId == account.id) {
            balance -= tx.amount;
          }
          if (tx.toAccountId == account.id) {
            balance += tx.amount;
          }
      }
    }

    return balance;
  }

  /// Tính tổng tài sản (tổng số dư của tất cả các ví đang hoạt động).
  static int calculateTotalBalance({
    required Iterable<AccountModel> accounts,
    required Iterable<TransactionModel> transactions,
  }) {
    var total = 0;
    for (final acc in accounts) {
      if (acc.isDeleted || acc.isArchived) continue;
      total += calculateAccountBalance(
        account: acc,
        transactions: transactions,
      );
    }
    return total;
  }

  /// Kiểm tra giao dịch CHI hoặc CHUYỂN KHOẢN có làm số dư ví âm hay không.
  /// Trả về `true` nếu cần cảnh báo (số dư sau giao dịch < 0 và KHÔNG phải ví thẻ tín dụng).
  static bool willCauseNegativeBalance({
    required AccountModel account,
    required Iterable<TransactionModel> existingTransactions,
    required int spendAmount,
    String? editingTransactionId,
  }) {
    if (account.isCreditCard) {
      return false;
    }
    final filtered = editingTransactionId == null
        ? existingTransactions
        : existingTransactions.where((t) => t.id != editingTransactionId);
    final currentBalance = calculateAccountBalance(
      account: account,
      transactions: filtered,
    );
    return (currentBalance - spendAmount) < 0;
  }

  /// Tính tổng THU trong tháng/năm (bỏ qua chuyển khoản và bản ghi xóa mềm).
  static int calculateMonthlyIncome({
    required Iterable<TransactionModel> transactions,
    required int month,
    required int year,
  }) {
    var total = 0;
    for (final tx in transactions) {
      if (tx.isDeleted) continue;
      if (tx.type == TransactionType.income &&
          tx.transactionDate.month == month &&
          tx.transactionDate.year == year) {
        total += tx.amount;
      }
    }
    return total;
  }

  /// Tính tổng CHI trong tháng/năm (bỏ qua chuyển khoản và bản ghi xóa mềm).
  static int calculateMonthlyExpense({
    required Iterable<TransactionModel> transactions,
    required int month,
    required int year,
  }) {
    var total = 0;
    for (final tx in transactions) {
      if (tx.isDeleted) continue;
      if (tx.type == TransactionType.expense &&
          tx.transactionDate.month == month &&
          tx.transactionDate.year == year) {
        total += tx.amount;
      }
    }
    return total;
  }

  /// Tính tổng CHI theo từng danh mục trong tháng/năm.
  static Map<String, int> calculateExpenseByCategory({
    required Iterable<TransactionModel> transactions,
    required int month,
    required int year,
  }) {
    final result = <String, int>{};
    for (final tx in transactions) {
      if (tx.isDeleted) continue;
      if (tx.type == TransactionType.expense &&
          tx.categoryId != null &&
          tx.transactionDate.month == month &&
          tx.transactionDate.year == year) {
        final catId = tx.categoryId!;
        result[catId] = (result[catId] ?? 0) + tx.amount;
      }
    }
    return result;
  }

  /// Lọc giao dịch theo khoảng ngày `[startDate, endDate]` (tính trọn ngày từ 00:00:00 đến 23:59:59).
  static List<TransactionModel> filterTransactionsByRange({
    required Iterable<TransactionModel> transactions,
    required DateTime startDate,
    required DateTime endDate,
  }) {
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    final end = DateTime(
      endDate.year,
      endDate.month,
      endDate.day,
      23,
      59,
      59,
      999,
    );

    return transactions.where((tx) {
      if (tx.isDeleted) return false;
      return !tx.transactionDate.isBefore(start) &&
          !tx.transactionDate.isAfter(end);
    }).toList();
  }

  /// Tính báo cáo tổng hợp cho một khoảng thời gian bất kỳ (Tuần / Tháng / Năm / Tùy chọn).
  static ({
    int totalIncome,
    int totalExpense,
    Map<String, int> expenseByCategory,
    SavingsRateResult savingsRate,
  })
  calculateRangeSummary({
    required Iterable<TransactionModel> transactions,
    required DateTime startDate,
    required DateTime endDate,
  }) {
    final filtered = filterTransactionsByRange(
      transactions: transactions,
      startDate: startDate,
      endDate: endDate,
    );

    var income = 0;
    var expense = 0;
    final byCategory = <String, int>{};

    for (final tx in filtered) {
      if (tx.type == TransactionType.income) {
        income += tx.amount;
      } else if (tx.type == TransactionType.expense) {
        expense += tx.amount;
        if (tx.categoryId != null) {
          byCategory[tx.categoryId!] =
              (byCategory[tx.categoryId!] ?? 0) + tx.amount;
        }
      }
    }

    return (
      totalIncome: income,
      totalExpense: expense,
      expenseByCategory: byCategory,
      savingsRate: calculateSavingsRate(
        totalIncome: income,
        totalExpense: expense,
      ),
    );
  }

  /// Tính dữ liệu cột Thu / Chi 6 tháng gần nhất tính tới `(currentMonth, currentYear)`.
  static List<({int month, int year, int income, int expense})>
  calculateLast6MonthsTrend({
    required Iterable<TransactionModel> transactions,
    required int currentMonth,
    required int currentYear,
  }) {
    final result = <({int month, int year, int income, int expense})>[];
    for (var i = 5; i >= 0; i--) {
      final dt = DateTime(currentYear, currentMonth - i, 1);
      final m = dt.month;
      final y = dt.year;
      final inc = calculateMonthlyIncome(
        transactions: transactions,
        month: m,
        year: y,
      );
      final exp = calculateMonthlyExpense(
        transactions: transactions,
        month: m,
        year: y,
      );
      result.add((month: m, year: y, income: inc, expense: exp));
    }
    return result;
  }

  /// So sánh chi tiêu tháng `(month, year)` với tháng liền trước.
  static ({
    int currentExpense,
    int previousExpense,
    int diffAmount,
    int? diffPercentage,
  })
  calculateMonthOverMonthComparison({
    required Iterable<TransactionModel> transactions,
    required int month,
    required int year,
  }) {
    final currentExp = calculateMonthlyExpense(
      transactions: transactions,
      month: month,
      year: year,
    );
    final prevDate = DateTime(year, month - 1, 1);
    final prevExp = calculateMonthlyExpense(
      transactions: transactions,
      month: prevDate.month,
      year: prevDate.year,
    );
    final diff = currentExp - prevExp;
    final int? pct = prevExp > 0 ? ((diff * 100) / prevExp).round() : null;

    return (
      currentExpense: currentExp,
      previousExpense: prevExp,
      diffAmount: diff,
      diffPercentage: pct,
    );
  }

  /// Tính tiến độ ngân sách của 1 danh mục trong tháng/năm.
  /// Chỉ tính giao dịch CHI của đúng danh mục, tháng, năm.
  /// Cảnh báo vàng từ 80%, đỏ từ 100%; thanh tiến độ giới hạn 100% nhưng vẫn hiển thị số vượt.
  static BudgetProgress calculateCategoryBudgetProgress({
    required BudgetModel budget,
    required Iterable<TransactionModel> transactions,
    CategoryModel? category,
  }) {
    var spent = 0;
    for (final tx in transactions) {
      if (tx.isDeleted) continue;
      if (tx.type == TransactionType.expense &&
          tx.categoryId == budget.categoryId &&
          tx.transactionDate.month == budget.month &&
          tx.transactionDate.year == budget.year) {
        spent += tx.amount;
      }
    }

    final limit = budget.amountLimit;
    final remaining = limit - spent;
    final overrun = spent > limit ? spent - limit : 0;

    final rawRatio = limit > 0 ? spent / limit : 0.0;
    final usagePercentage = (rawRatio * 100).round();
    final progressBarValue = rawRatio.clamp(0.0, 1.0);

    final BudgetAlertLevel alertLevel;
    if (spent >= limit && limit > 0) {
      alertLevel = BudgetAlertLevel.danger100;
    } else if (limit > 0 && spent * 100 >= limit * 80) {
      alertLevel = BudgetAlertLevel.warning80;
    } else {
      alertLevel = BudgetAlertLevel.normal;
    }

    return BudgetProgress(
      budget: budget,
      category: category,
      spentAmount: spent,
      remainingAmount: remaining,
      overrunAmount: overrun,
      usagePercentage: usagePercentage,
      progressBarValue: progressBarValue,
      alertLevel: alertLevel,
    );
  }

  /// Tính tổng ngân sách, tổng đã chi trong các ngân sách và số tiền ngân sách còn lại.
  static ({int totalLimit, int totalSpent, int totalRemaining})
  calculateMonthlyBudgetSummary({
    required Iterable<BudgetModel> budgets,
    required Iterable<TransactionModel> transactions,
    required int month,
    required int year,
  }) {
    var totalLimit = 0;
    var totalSpent = 0;

    for (final budget in budgets) {
      if (budget.isDeleted) continue;
      if (budget.month != month || budget.year != year) continue;

      final progress = calculateCategoryBudgetProgress(
        budget: budget,
        transactions: transactions,
      );
      totalLimit += budget.amountLimit;
      totalSpent += progress.spentAmount;
    }

    return (
      totalLimit: totalLimit,
      totalSpent: totalSpent,
      totalRemaining: totalLimit - totalSpent,
    );
  }

  /// Dự báo vượt ngân sách:
  /// Dự báo = chi đến nay ÷ số ngày đã qua × số ngày trong tháng.
  /// Ẩn dự báo khi mới qua dưới 4 ngày (daysElapsed < 4).
  /// Cũng tính ngày dự kiến chạm ngân sách: (budgetLimit / (spentSoFar / daysElapsed)).round()
  static BudgetForecast calculateBudgetForecast({
    required int spentSoFar,
    required int budgetLimit,
    required int daysElapsed,
    required int daysInMonth,
  }) {
    if (daysElapsed < 4 || daysInMonth <= 0) {
      return BudgetForecast(
        isVisible: false,
        daysElapsed: daysElapsed,
        daysInMonth: daysInMonth,
        spentSoFar: spentSoFar,
        budgetLimit: budgetLimit,
        projectedTotalSpend: 0,
        projectedOverrunAmount: 0,
        estimatedReachLimitDay: null,
      );
    }

    final projectedTotal = ((spentSoFar * daysInMonth) / daysElapsed).round();
    final overrun = projectedTotal > budgetLimit
        ? projectedTotal - budgetLimit
        : 0;

    int? reachDay;
    if (spentSoFar > 0 && budgetLimit > 0 && projectedTotal >= budgetLimit) {
      final exactDay = (budgetLimit * daysElapsed) / spentSoFar;
      reachDay = exactDay.round().clamp(1, daysInMonth);
    }

    return BudgetForecast(
      isVisible: true,
      daysElapsed: daysElapsed,
      daysInMonth: daysInMonth,
      spentSoFar: spentSoFar,
      budgetLimit: budgetLimit,
      projectedTotalSpend: projectedTotal,
      projectedOverrunAmount: overrun,
      estimatedReachLimitDay: reachDay,
    );
  }

  /// Tính tỷ lệ tiết kiệm = (thu - chi) ÷ thu.
  /// Khi thu = 0 hiển thị "—", không chia cho 0.
  static SavingsRateResult calculateSavingsRate({
    required int totalIncome,
    required int totalExpense,
  }) {
    final netSavings = totalIncome - totalExpense;
    if (totalIncome <= 0) {
      return SavingsRateResult(
        totalIncome: totalIncome,
        totalExpense: totalExpense,
        netSavings: netSavings,
        percentage: null,
        displayText: '—',
      );
    }

    final pct = ((netSavings * 100) / totalIncome).round();
    return SavingsRateResult(
      totalIncome: totalIncome,
      totalExpense: totalExpense,
      netSavings: netSavings,
      percentage: pct,
      displayText: '$pct%',
    );
  }
}
