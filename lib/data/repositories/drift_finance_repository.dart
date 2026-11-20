import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/domain_models.dart';
import '../../domain/repositories/finance_repository.dart';
import '../../domain/services/finance_calculator.dart';
import '../database/app_database.dart';

class DriftFinanceRepository implements FinanceRepository {
  final AppDatabase _db;

  DriftFinanceRepository(this._db);

  AccountModel _mapAccount(Account row) {
    return AccountModel(
      id: row.id,
      name: row.name,
      type: AccountType.fromValue(row.type),
      initialBalance: row.initialBalance,
      colorValue: row.colorValue,
      iconCode: row.iconCode,
      isArchived: row.isArchived,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      deletedAt: row.deletedAt,
    );
  }

  CategoryModel _mapCategory(Category row) {
    return CategoryModel(
      id: row.id,
      name: row.name,
      type: CategoryType.fromValue(row.type),
      colorValue: row.colorValue,
      iconCode: row.iconCode,
      isDefault: row.isDefault,
      isArchived: row.isArchived,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      deletedAt: row.deletedAt,
    );
  }

  TransactionModel _mapTransaction(Transaction row) {
    return TransactionModel(
      id: row.id,
      type: TransactionType.fromValue(row.type),
      amount: row.amount,
      accountId: row.accountId,
      toAccountId: row.toAccountId,
      categoryId: row.categoryId,
      transactionDate: row.transactionDate,
      note: row.note,
      recurringRuleId: row.recurringRuleId,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      deletedAt: row.deletedAt,
    );
  }

  BudgetModel _mapBudget(Budget row) {
    return BudgetModel(
      id: row.id,
      categoryId: row.categoryId,
      amountLimit: row.amountLimit,
      month: row.month,
      year: row.year,
      notified80: row.notified80,
      notified100: row.notified100,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      deletedAt: row.deletedAt,
    );
  }

  RecurringRuleModel _mapRecurringRule(RecurringRule row) {
    return RecurringRuleModel(
      id: row.id,
      type: TransactionType.fromValue(row.type),
      amount: row.amount,
      accountId: row.accountId,
      categoryId: row.categoryId,
      note: row.note,
      frequency: RecurringFrequency.fromValue(row.frequency),
      anchorDay: row.anchorDay,
      nextRunDate: row.nextRunDate,
      isActive: row.isActive,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      deletedAt: row.deletedAt,
    );
  }

  @override
  Stream<List<AccountModel>> watchActiveAccounts() {
    return _db.accountsDao.watchActiveAccounts().map(
      (rows) => rows.map(_mapAccount).toList(),
    );
  }

  @override
  Stream<List<AccountModel>> watchArchivedAccounts() {
    return (_db.select(_db.accounts)
          ..where((t) => t.deletedAt.isNull() & t.isArchived.equals(true))
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .watch()
        .map((rows) => rows.map(_mapAccount).toList());
  }

  @override
  Future<List<AccountModel>> getActiveAccounts() async {
    final rows = await _db.accountsDao.getActiveAccounts();
    return rows.map(_mapAccount).toList();
  }

  @override
  Future<void> saveAccount(AccountModel account) {
    return _db.accountsDao.upsertAccount(
      AccountsCompanion(
        id: Value(account.id),
        name: Value(account.name),
        type: Value(account.type.value),
        initialBalance: Value(account.initialBalance),
        colorValue: Value(account.colorValue),
        iconCode: Value(account.iconCode),
        isArchived: Value(account.isArchived),
        createdAt: Value(account.createdAt),
        updatedAt: Value(account.updatedAt),
        deletedAt: Value(account.deletedAt),
      ),
    );
  }

  @override
  Future<void> deleteOrArchiveAccount(String accountId, {DateTime? now}) {
    return _db.accountsDao.softDeleteOrArchiveAccount(
      accountId,
      now ?? DateTime.now(),
    );
  }

  @override
  Future<void> restoreAccount(String accountId, {DateTime? now}) {
    final ts = now ?? DateTime.now();
    return (_db.update(
      _db.accounts,
    )..where((t) => t.id.equals(accountId))).write(
      AccountsCompanion(
        isArchived: const Value(false),
        deletedAt: const Value(null),
        updatedAt: Value(ts),
      ),
    );
  }

  @override
  Stream<List<CategoryModel>> watchActiveCategories({CategoryType? type}) {
    return _db.categoriesDao
        .watchActiveCategories(type: type?.value)
        .map((rows) => rows.map(_mapCategory).toList());
  }

  @override
  Stream<List<CategoryModel>> watchArchivedCategories({CategoryType? type}) {
    final query = _db.select(_db.categories)
      ..where((t) {
        final base = t.deletedAt.isNull() & t.isArchived.equals(true);
        if (type != null) {
          return base & t.type.equals(type.value);
        }
        return base;
      })
      ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]);
    return query.watch().map((rows) => rows.map(_mapCategory).toList());
  }

  @override
  Future<List<CategoryModel>> getActiveCategories({CategoryType? type}) async {
    final rows = await _db.categoriesDao.getActiveCategories(type: type?.value);
    return rows.map(_mapCategory).toList();
  }

  @override
  Future<void> saveCategory(CategoryModel category) {
    return _db.categoriesDao.upsertCategory(
      CategoriesCompanion(
        id: Value(category.id),
        name: Value(category.name),
        type: Value(category.type.value),
        colorValue: Value(category.colorValue),
        iconCode: Value(category.iconCode),
        isDefault: Value(category.isDefault),
        isArchived: Value(category.isArchived),
        createdAt: Value(category.createdAt),
        updatedAt: Value(category.updatedAt),
        deletedAt: Value(category.deletedAt),
      ),
    );
  }

  @override
  Future<void> deleteOrArchiveCategory(String categoryId, {DateTime? now}) {
    return _db.categoriesDao.softDeleteOrArchiveCategory(
      categoryId,
      now ?? DateTime.now(),
    );
  }

  @override
  Future<void> restoreCategory(String categoryId, {DateTime? now}) {
    final ts = now ?? DateTime.now();
    return (_db.update(
      _db.categories,
    )..where((t) => t.id.equals(categoryId))).write(
      CategoriesCompanion(
        isArchived: const Value(false),
        deletedAt: const Value(null),
        updatedAt: Value(ts),
      ),
    );
  }

  @override
  Stream<List<TransactionModel>> watchActiveTransactions() {
    return _db.transactionsDao.watchActiveTransactions().map(
      (rows) => rows.map(_mapTransaction).toList(),
    );
  }

  @override
  Future<List<TransactionModel>> getActiveTransactions() async {
    final rows = await _db.transactionsDao.getActiveTransactions();
    return rows.map(_mapTransaction).toList();
  }

  Future<void> _validateCategoryMatchesType({
    required TransactionType txType,
    required String? categoryId,
  }) async {
    if (txType == TransactionType.transfer) return;
    if (categoryId == null || categoryId.trim().isEmpty) {
      throw ArgumentError('Vui lòng chọn danh mục thu/chi');
    }
    final categoryRow = await _db.categoriesDao.getCategoryById(categoryId);
    if (categoryRow == null) {
      throw ArgumentError('Danh mục được chọn không tồn tại hoặc đã bị xóa');
    }
    if (categoryRow.type != txType.value) {
      throw ArgumentError(
        'Danh mục "${categoryRow.name}" không khớp với loại giao dịch (${txType.label})',
      );
    }
  }

  @override
  Future<void> saveTransaction(TransactionModel transaction) async {
    final error = FinanceCalculator.validateTransaction(
      type: transaction.type,
      amount: transaction.amount,
      accountId: transaction.accountId,
      toAccountId: transaction.toAccountId,
      categoryId: transaction.categoryId,
      transactionDate: transaction.transactionDate,
    );
    if (error != null) {
      throw ArgumentError(error);
    }

    await _validateCategoryMatchesType(
      txType: transaction.type,
      categoryId: transaction.categoryId,
    );

    await _db.transactionsDao.upsertTransaction(
      TransactionsCompanion(
        id: Value(transaction.id),
        type: Value(transaction.type.value),
        amount: Value(transaction.amount),
        accountId: Value(transaction.accountId),
        toAccountId: Value(transaction.toAccountId),
        categoryId: Value(transaction.categoryId),
        transactionDate: Value(transaction.transactionDate),
        note: Value(transaction.note),
        recurringRuleId: Value(transaction.recurringRuleId),
        createdAt: Value(transaction.createdAt),
        updatedAt: Value(transaction.updatedAt),
        deletedAt: Value(transaction.deletedAt),
      ),
    );
  }

  @override
  Future<void> softDeleteTransaction(String transactionId, {DateTime? now}) {
    return _db.transactionsDao.softDeleteTransaction(
      transactionId,
      now ?? DateTime.now(),
    );
  }

  @override
  Future<void> restoreTransaction(String transactionId, {DateTime? now}) {
    return _db.transactionsDao.restoreTransaction(
      transactionId,
      now ?? DateTime.now(),
    );
  }

  @override
  Stream<List<BudgetModel>> watchBudgetsByMonth(int month, int year) {
    return _db.budgetsDao
        .watchBudgetsByMonth(month, year)
        .map((rows) => rows.map(_mapBudget).toList());
  }

  @override
  Future<List<BudgetModel>> getBudgetsByMonth(int month, int year) async {
    final rows = await _db.budgetsDao.getBudgetsByMonth(month, year);
    return rows.map(_mapBudget).toList();
  }

  @override
  Future<void> saveBudget(BudgetModel budget) {
    if (budget.amountLimit <= 0) {
      throw ArgumentError('Hạn mức ngân sách phải lớn hơn 0');
    }
    return _db.budgetsDao.upsertBudget(
      BudgetsCompanion(
        id: Value(budget.id),
        categoryId: Value(budget.categoryId),
        amountLimit: Value(budget.amountLimit),
        month: Value(budget.month),
        year: Value(budget.year),
        notified80: Value(budget.notified80),
        notified100: Value(budget.notified100),
        createdAt: Value(budget.createdAt),
        updatedAt: Value(budget.updatedAt),
        deletedAt: Value(budget.deletedAt),
      ),
    );
  }

  @override
  Future<void> softDeleteBudget(String budgetId, {DateTime? now}) {
    return _db.budgetsDao.softDeleteBudget(budgetId, now ?? DateTime.now());
  }

  @override
  Stream<List<RecurringRuleModel>> watchActiveRecurringRules() {
    return _db.recurringRulesDao.watchActiveRules().map(
      (rows) => rows.map(_mapRecurringRule).toList(),
    );
  }

  @override
  Future<List<RecurringRuleModel>> getActiveRecurringRules() async {
    final rows = await _db.recurringRulesDao.getActiveRules();
    return rows.map(_mapRecurringRule).toList();
  }

  @override
  Future<void> saveRecurringRule(RecurringRuleModel rule) async {
    if (rule.amount <= 0) {
      throw ArgumentError('Số tiền định kỳ phải lớn hơn 0');
    }
    if (rule.isActive && !rule.isDeleted) {
      await _validateCategoryMatchesType(
        txType: rule.type,
        categoryId: rule.categoryId,
      );
    }

    await _db.recurringRulesDao.upsertRule(
      RecurringRulesCompanion(
        id: Value(rule.id),
        type: Value(rule.type.value),
        amount: Value(rule.amount),
        accountId: Value(rule.accountId),
        categoryId: Value(rule.categoryId),
        note: Value(rule.note),
        frequency: Value(rule.frequency.value),
        anchorDay: Value(rule.anchorDay),
        nextRunDate: Value(rule.nextRunDate),
        isActive: Value(rule.isActive),
        createdAt: Value(rule.createdAt),
        updatedAt: Value(rule.updatedAt),
        deletedAt: Value(rule.deletedAt),
      ),
    );
  }

  @override
  Future<void> softDeleteRecurringRule(String ruleId, {DateTime? now}) {
    return _db.recurringRulesDao.softDeleteRule(ruleId, now ?? DateTime.now());
  }

  @override
  Future<List<AccountModel>> getAllAccountsForSync() async {
    final rows = await _db.select(_db.accounts).get();
    return rows.map(_mapAccount).toList();
  }

  @override
  Future<List<CategoryModel>> getAllCategoriesForSync() async {
    final rows = await _db.select(_db.categories).get();
    return rows.map(_mapCategory).toList();
  }

  @override
  Future<List<TransactionModel>> getAllTransactionsForSync() async {
    final rows = await _db.select(_db.transactions).get();
    return rows.map(_mapTransaction).toList();
  }

  @override
  Future<List<BudgetModel>> getAllBudgetsForSync() async {
    final rows = await _db.select(_db.budgets).get();
    return rows.map(_mapBudget).toList();
  }

  @override
  Future<List<RecurringRuleModel>> getAllRecurringRulesForSync() async {
    final rows = await _db.select(_db.recurringRules).get();
    return rows.map(_mapRecurringRule).toList();
  }

  @override
  Future<void> upsertAccountFromSync(AccountModel account) {
    return _db
        .into(_db.accounts)
        .insertOnConflictUpdate(
          AccountsCompanion(
            id: Value(account.id),
            name: Value(account.name),
            type: Value(account.type.value),
            initialBalance: Value(account.initialBalance),
            colorValue: Value(account.colorValue),
            iconCode: Value(account.iconCode),
            isArchived: Value(account.isArchived),
            createdAt: Value(account.createdAt),
            updatedAt: Value(account.updatedAt),
            deletedAt: Value(account.deletedAt),
          ),
        );
  }

  @override
  Future<void> upsertCategoryFromSync(CategoryModel category) {
    return _db
        .into(_db.categories)
        .insertOnConflictUpdate(
          CategoriesCompanion(
            id: Value(category.id),
            name: Value(category.name),
            type: Value(category.type.value),
            colorValue: Value(category.colorValue),
            iconCode: Value(category.iconCode),
            isDefault: Value(category.isDefault),
            isArchived: Value(category.isArchived),
            createdAt: Value(category.createdAt),
            updatedAt: Value(category.updatedAt),
            deletedAt: Value(category.deletedAt),
          ),
        );
  }

  @override
  Future<void> upsertTransactionFromSync(TransactionModel transaction) {
    return _db
        .into(_db.transactions)
        .insertOnConflictUpdate(
          TransactionsCompanion(
            id: Value(transaction.id),
            type: Value(transaction.type.value),
            amount: Value(transaction.amount),
            accountId: Value(transaction.accountId),
            toAccountId: Value(transaction.toAccountId),
            categoryId: Value(transaction.categoryId),
            transactionDate: Value(transaction.transactionDate),
            note: Value(transaction.note),
            recurringRuleId: Value(transaction.recurringRuleId),
            createdAt: Value(transaction.createdAt),
            updatedAt: Value(transaction.updatedAt),
            deletedAt: Value(transaction.deletedAt),
          ),
        );
  }

  @override
  Future<void> upsertBudgetFromSync(BudgetModel budget) async {
    final existing = await _db.budgetsDao.getBudgetByCategoryAndPeriod(
      budget.categoryId,
      budget.month,
      budget.year,
    );
    if (existing != null && existing.id != budget.id) {
      await (_db.update(
        _db.budgets,
      )..where((t) => t.id.equals(existing.id))).write(
        BudgetsCompanion(
          amountLimit: Value(budget.amountLimit),
          notified80: Value(budget.notified80),
          notified100: Value(budget.notified100),
          updatedAt: Value(budget.updatedAt),
          deletedAt: Value(budget.deletedAt),
        ),
      );
      return;
    }

    await _db
        .into(_db.budgets)
        .insertOnConflictUpdate(
          BudgetsCompanion(
            id: Value(budget.id),
            categoryId: Value(budget.categoryId),
            amountLimit: Value(budget.amountLimit),
            month: Value(budget.month),
            year: Value(budget.year),
            notified80: Value(budget.notified80),
            notified100: Value(budget.notified100),
            createdAt: Value(budget.createdAt),
            updatedAt: Value(budget.updatedAt),
            deletedAt: Value(budget.deletedAt),
          ),
        );
  }

  @override
  Future<void> upsertRecurringRuleFromSync(RecurringRuleModel rule) {
    return _db
        .into(_db.recurringRules)
        .insertOnConflictUpdate(
          RecurringRulesCompanion(
            id: Value(rule.id),
            type: Value(rule.type.value),
            amount: Value(rule.amount),
            accountId: Value(rule.accountId),
            categoryId: Value(rule.categoryId),
            note: Value(rule.note),
            frequency: Value(rule.frequency.value),
            anchorDay: Value(rule.anchorDay),
            nextRunDate: Value(rule.nextRunDate),
            isActive: Value(rule.isActive),
            createdAt: Value(rule.createdAt),
            updatedAt: Value(rule.updatedAt),
            deletedAt: Value(rule.deletedAt),
          ),
        );
  }
}

final financeRepositoryProvider = Provider<FinanceRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return DriftFinanceRepository(db);
});
