import '../models/domain_models.dart';

abstract class FinanceRepository {
  // Accounts
  Stream<List<AccountModel>> watchActiveAccounts();
  Future<List<AccountModel>> getActiveAccounts();
  Future<void> saveAccount(AccountModel account);
  Future<void> deleteOrArchiveAccount(String accountId, {DateTime? now});

  // Categories
  Stream<List<CategoryModel>> watchActiveCategories({CategoryType? type});
  Future<List<CategoryModel>> getActiveCategories({CategoryType? type});
  Future<void> saveCategory(CategoryModel category);
  Future<void> deleteOrArchiveCategory(String categoryId, {DateTime? now});

  // Transactions
  Stream<List<TransactionModel>> watchActiveTransactions();
  Future<List<TransactionModel>> getActiveTransactions();
  Future<void> saveTransaction(TransactionModel transaction);
  Future<void> softDeleteTransaction(String transactionId, {DateTime? now});
  Future<void> restoreTransaction(String transactionId, {DateTime? now});

  // Budgets
  Stream<List<BudgetModel>> watchBudgetsByMonth(int month, int year);
  Future<List<BudgetModel>> getBudgetsByMonth(int month, int year);
  Future<void> saveBudget(BudgetModel budget);
  Future<void> softDeleteBudget(String budgetId, {DateTime? now});

  // Recurring Rules
  Stream<List<RecurringRuleModel>> watchActiveRecurringRules();
  Future<List<RecurringRuleModel>> getActiveRecurringRules();
  Future<void> saveRecurringRule(RecurringRuleModel rule);
  Future<void> softDeleteRecurringRule(String ruleId, {DateTime? now});
}
