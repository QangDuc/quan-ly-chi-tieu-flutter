import '../models/domain_models.dart';

abstract class FinanceRepository {
  // Accounts
  Stream<List<AccountModel>> watchActiveAccounts();
  Stream<List<AccountModel>> watchArchivedAccounts();
  Future<List<AccountModel>> getActiveAccounts();
  Future<void> saveAccount(AccountModel account);
  Future<void> deleteOrArchiveAccount(String accountId, {DateTime? now});
  Future<void> restoreAccount(String accountId, {DateTime? now});

  // Categories
  Stream<List<CategoryModel>> watchActiveCategories({CategoryType? type});
  Stream<List<CategoryModel>> watchArchivedCategories({CategoryType? type});
  Future<List<CategoryModel>> getActiveCategories({CategoryType? type});
  Future<void> saveCategory(CategoryModel category);
  Future<void> deleteOrArchiveCategory(String categoryId, {DateTime? now});
  Future<void> restoreCategory(String categoryId, {DateTime? now});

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

  // Cloud Sync (bao gồm cả bản ghi đã xóa mềm / lưu trữ để đồng bộ 2 chiều)
  Future<List<AccountModel>> getAllAccountsForSync();
  Future<List<CategoryModel>> getAllCategoriesForSync();
  Future<List<TransactionModel>> getAllTransactionsForSync();
  Future<List<BudgetModel>> getAllBudgetsForSync();
  Future<List<RecurringRuleModel>> getAllRecurringRulesForSync();

  Future<void> upsertAccountFromSync(AccountModel account);
  Future<void> upsertCategoryFromSync(CategoryModel category);
  Future<void> upsertTransactionFromSync(TransactionModel transaction);
  Future<void> upsertBudgetFromSync(BudgetModel budget);
  Future<void> upsertRecurringRuleFromSync(RecurringRuleModel rule);
}
