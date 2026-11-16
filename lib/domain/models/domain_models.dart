enum AccountType {
  cash('cash', 'Tiền mặt'),
  bank('bank', 'Ngân hàng'),
  ewallet('ewallet', 'Ví điện tử'),
  credit('credit', 'Thẻ tín dụng');

  final String value;
  final String label;
  const AccountType(this.value, this.label);

  static AccountType fromValue(String value) {
    return AccountType.values.firstWhere(
      (e) => e.value == value,
      orElse: () => AccountType.cash,
    );
  }
}

enum TransactionType {
  expense('expense', 'Chi tiêu'),
  income('income', 'Thu nhập'),
  transfer('transfer', 'Chuyển khoản');

  final String value;
  final String label;
  const TransactionType(this.value, this.label);

  static TransactionType fromValue(String value) {
    return TransactionType.values.firstWhere(
      (e) => e.value == value,
      orElse: () => TransactionType.expense,
    );
  }
}

enum CategoryType {
  expense('expense', 'Chi tiêu'),
  income('income', 'Thu nhập');

  final String value;
  final String label;
  const CategoryType(this.value, this.label);

  static CategoryType fromValue(String value) {
    return CategoryType.values.firstWhere(
      (e) => e.value == value,
      orElse: () => CategoryType.expense,
    );
  }
}

enum RecurringFrequency {
  daily('daily', 'Hàng ngày'),
  weekly('weekly', 'Hàng tuần'),
  monthly('monthly', 'Hàng tháng');

  final String value;
  final String label;
  const RecurringFrequency(this.value, this.label);

  static RecurringFrequency fromValue(String value) {
    return RecurringFrequency.values.firstWhere(
      (e) => e.value == value,
      orElse: () => RecurringFrequency.monthly,
    );
  }
}

enum BudgetAlertLevel {
  normal, // < 80%
  warning80, // >= 80% và < 100% (Vàng #A16207)
  danger100, // >= 100% (Đỏ cam #C2410C)
}

class AccountModel {
  final String id;
  final String name;
  final AccountType type;
  final int initialBalance;
  final int colorValue;
  final int iconCode;
  final bool isArchived;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  const AccountModel({
    required this.id,
    required this.name,
    required this.type,
    required this.initialBalance,
    required this.colorValue,
    required this.iconCode,
    this.isArchived = false,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  bool get isDeleted => deletedAt != null;
  bool get isCreditCard => type == AccountType.credit;
}

class CategoryModel {
  final String id;
  final String name;
  final CategoryType type;
  final int colorValue;
  final int iconCode;
  final bool isDefault;
  final bool isArchived;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  const CategoryModel({
    required this.id,
    required this.name,
    required this.type,
    required this.colorValue,
    required this.iconCode,
    this.isDefault = false,
    this.isArchived = false,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  bool get isDeleted => deletedAt != null;
}

class TransactionModel {
  final String id;
  final TransactionType type;
  final int amount;
  final String accountId;
  final String? toAccountId;
  final String? categoryId;
  final DateTime transactionDate;
  final String? note;
  final String? recurringRuleId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  const TransactionModel({
    required this.id,
    required this.type,
    required this.amount,
    required this.accountId,
    this.toAccountId,
    this.categoryId,
    required this.transactionDate,
    this.note,
    this.recurringRuleId,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  bool get isDeleted => deletedAt != null;
}

class BudgetModel {
  final String id;
  final String categoryId;
  final int amountLimit;
  final int month;
  final int year;
  final bool notified80;
  final bool notified100;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  const BudgetModel({
    required this.id,
    required this.categoryId,
    required this.amountLimit,
    required this.month,
    required this.year,
    this.notified80 = false,
    this.notified100 = false,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  bool get isDeleted => deletedAt != null;
}

class RecurringRuleModel {
  final String id;
  final TransactionType type; // expense hoặc income
  final int amount;
  final String accountId;
  final String? categoryId;
  final String? note;
  final RecurringFrequency frequency;
  final int anchorDay;
  final DateTime nextRunDate;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  RecurringRuleModel({
    required this.id,
    required this.type,
    required this.amount,
    required this.accountId,
    this.categoryId,
    this.note,
    required this.frequency,
    int? anchorDay,
    required this.nextRunDate,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  }) : anchorDay = anchorDay ?? nextRunDate.day;

  bool get isDeleted => deletedAt != null;
}

class BudgetProgress {
  final BudgetModel budget;
  final CategoryModel? category;
  final int spentAmount;
  final int remainingAmount;
  final int overrunAmount;
  final int usagePercentage;
  final double progressBarValue; // Giới hạn 0.0 -> 1.0 (100%)
  final BudgetAlertLevel alertLevel;

  const BudgetProgress({
    required this.budget,
    this.category,
    required this.spentAmount,
    required this.remainingAmount,
    required this.overrunAmount,
    required this.usagePercentage,
    required this.progressBarValue,
    required this.alertLevel,
  });

  bool get isOverBudget => spentAmount > budget.amountLimit;
}

class BudgetForecast {
  final bool isVisible;
  final int daysElapsed;
  final int daysInMonth;
  final int spentSoFar;
  final int budgetLimit;
  final int projectedTotalSpend;
  final int projectedOverrunAmount;
  final int? estimatedReachLimitDay;

  const BudgetForecast({
    required this.isVisible,
    required this.daysElapsed,
    required this.daysInMonth,
    required this.spentSoFar,
    required this.budgetLimit,
    required this.projectedTotalSpend,
    required this.projectedOverrunAmount,
    this.estimatedReachLimitDay,
  });

  bool get willExceedBudget =>
      isVisible && budgetLimit > 0 && projectedTotalSpend > budgetLimit;
}

class SavingsRateResult {
  final int totalIncome;
  final int totalExpense;
  final int netSavings;
  final int? percentage;
  final String displayText;

  const SavingsRateResult({
    required this.totalIncome,
    required this.totalExpense,
    required this.netSavings,
    required this.percentage,
    required this.displayText,
  });
}
