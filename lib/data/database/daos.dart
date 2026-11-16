import 'package:drift/drift.dart';

import 'app_database.dart';
import 'tables.dart';

part 'daos.g.dart';

@DriftAccessor(tables: [Accounts, Transactions])
class AccountsDao extends DatabaseAccessor<AppDatabase>
    with _$AccountsDaoMixin {
  AccountsDao(super.db);

  Stream<List<Account>> watchActiveAccounts() {
    return (select(accounts)
          ..where((t) => t.deletedAt.isNull() & t.isArchived.equals(false))
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .watch();
  }

  Future<List<Account>> getActiveAccounts() {
    return (select(accounts)
          ..where((t) => t.deletedAt.isNull() & t.isArchived.equals(false))
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .get();
  }

  Future<Account?> getAccountById(String id) {
    return (select(
      accounts,
    )..where((t) => t.id.equals(id) & t.deletedAt.isNull())).getSingleOrNull();
  }

  Future<void> upsertAccount(AccountsCompanion entry) {
    return into(accounts).insertOnConflictUpdate(entry);
  }

  Future<bool> hasTransactionsForAccount(String accountId) async {
    final query = select(transactions)
      ..where(
        (t) =>
            t.deletedAt.isNull() &
            (t.accountId.equals(accountId) | t.toAccountId.equals(accountId)),
      )
      ..limit(1);
    final list = await query.get();
    return list.isNotEmpty;
  }

  Future<int> softDeleteOrArchiveAccount(String accountId, DateTime now) async {
    final hasTx = await hasTransactionsForAccount(accountId);
    if (hasTx) {
      return (update(accounts)..where((t) => t.id.equals(accountId))).write(
        AccountsCompanion(isArchived: const Value(true), updatedAt: Value(now)),
      );
    }
    return (update(accounts)..where((t) => t.id.equals(accountId))).write(
      AccountsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
  }
}

@DriftAccessor(tables: [Categories, Transactions])
class CategoriesDao extends DatabaseAccessor<AppDatabase>
    with _$CategoriesDaoMixin {
  CategoriesDao(super.db);

  Stream<List<Category>> watchActiveCategories({String? type}) {
    final query = select(categories)
      ..where((t) {
        final base = t.deletedAt.isNull() & t.isArchived.equals(false);
        if (type != null) {
          return base & t.type.equals(type);
        }
        return base;
      })
      ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]);
    return query.watch();
  }

  Future<List<Category>> getActiveCategories({String? type}) {
    final query = select(categories)
      ..where((t) {
        final base = t.deletedAt.isNull() & t.isArchived.equals(false);
        if (type != null) {
          return base & t.type.equals(type);
        }
        return base;
      })
      ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]);
    return query.get();
  }

  Future<Category?> getCategoryById(String id) {
    return (select(
      categories,
    )..where((t) => t.id.equals(id) & t.deletedAt.isNull())).getSingleOrNull();
  }

  Future<void> upsertCategory(CategoriesCompanion entry) {
    return into(categories).insertOnConflictUpdate(entry);
  }

  Future<bool> hasTransactionsForCategory(String categoryId) async {
    final query = select(transactions)
      ..where((t) => t.deletedAt.isNull() & t.categoryId.equals(categoryId))
      ..limit(1);
    final list = await query.get();
    return list.isNotEmpty;
  }

  Future<int> softDeleteOrArchiveCategory(
    String categoryId,
    DateTime now,
  ) async {
    final hasTx = await hasTransactionsForCategory(categoryId);
    if (hasTx) {
      return (update(categories)..where((t) => t.id.equals(categoryId))).write(
        CategoriesCompanion(
          isArchived: const Value(true),
          updatedAt: Value(now),
        ),
      );
    }
    return (update(categories)..where((t) => t.id.equals(categoryId))).write(
      CategoriesCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
  }
}

@DriftAccessor(tables: [Transactions])
class TransactionsDao extends DatabaseAccessor<AppDatabase>
    with _$TransactionsDaoMixin {
  TransactionsDao(super.db);

  Stream<List<Transaction>> watchActiveTransactions() {
    return (select(transactions)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([
            (t) => OrderingTerm.desc(t.transactionDate),
            (t) => OrderingTerm.desc(t.createdAt),
          ]))
        .watch();
  }

  Future<List<Transaction>> getActiveTransactions() {
    return (select(transactions)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([
            (t) => OrderingTerm.desc(t.transactionDate),
            (t) => OrderingTerm.desc(t.createdAt),
          ]))
        .get();
  }

  Future<Transaction?> getTransactionById(String id) {
    return (select(
      transactions,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<void> upsertTransaction(TransactionsCompanion entry) {
    return into(transactions).insertOnConflictUpdate(entry);
  }

  Future<int> softDeleteTransaction(String id, DateTime now) {
    return (update(transactions)..where((t) => t.id.equals(id))).write(
      TransactionsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
  }

  Future<int> restoreTransaction(String id, DateTime now) {
    return (update(transactions)..where((t) => t.id.equals(id))).write(
      TransactionsCompanion(
        deletedAt: const Value(null),
        updatedAt: Value(now),
      ),
    );
  }
}

@DriftAccessor(tables: [Budgets])
class BudgetsDao extends DatabaseAccessor<AppDatabase> with _$BudgetsDaoMixin {
  BudgetsDao(super.db);

  Stream<List<Budget>> watchBudgetsByMonth(int month, int year) {
    return (select(budgets)
          ..where(
            (t) =>
                t.deletedAt.isNull() &
                t.month.equals(month) &
                t.year.equals(year),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .watch();
  }

  Future<List<Budget>> getBudgetsByMonth(int month, int year) {
    return (select(budgets)
          ..where(
            (t) =>
                t.deletedAt.isNull() &
                t.month.equals(month) &
                t.year.equals(year),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .get();
  }

  Future<Budget?> getBudgetByCategoryAndPeriod(
    String categoryId,
    int month,
    int year,
  ) {
    return (select(budgets)..where(
          (t) =>
              t.categoryId.equals(categoryId) &
              t.month.equals(month) &
              t.year.equals(year),
        ))
        .getSingleOrNull();
  }

  Future<void> upsertBudget(BudgetsCompanion entry) async {
    if (entry.categoryId.present && entry.month.present && entry.year.present) {
      final existing = await getBudgetByCategoryAndPeriod(
        entry.categoryId.value,
        entry.month.value,
        entry.year.value,
      );
      if (existing != null) {
        await (update(budgets)..where((t) => t.id.equals(existing.id))).write(
          BudgetsCompanion(
            amountLimit: entry.amountLimit,
            notified80: entry.notified80,
            notified100: entry.notified100,
            updatedAt: entry.updatedAt,
            deletedAt: const Value(null),
          ),
        );
        return;
      }
    }
    await into(budgets).insertOnConflictUpdate(entry);
  }

  Future<int> softDeleteBudget(String id, DateTime now) {
    return (update(budgets)..where((t) => t.id.equals(id))).write(
      BudgetsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
  }
}

@DriftAccessor(tables: [RecurringRules])
class RecurringRulesDao extends DatabaseAccessor<AppDatabase>
    with _$RecurringRulesDaoMixin {
  RecurringRulesDao(super.db);

  Stream<List<RecurringRule>> watchActiveRules() {
    return (select(recurringRules)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.nextRunDate)]))
        .watch();
  }

  Future<List<RecurringRule>> getActiveRules() {
    return (select(recurringRules)
          ..where((t) => t.deletedAt.isNull() & t.isActive.equals(true))
          ..orderBy([(t) => OrderingTerm.asc(t.nextRunDate)]))
        .get();
  }

  Future<void> upsertRule(RecurringRulesCompanion entry) {
    return into(recurringRules).insertOnConflictUpdate(entry);
  }

  Future<int> softDeleteRule(String id, DateTime now) {
    return (update(recurringRules)..where((t) => t.id.equals(id))).write(
      RecurringRulesCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
  }
}
