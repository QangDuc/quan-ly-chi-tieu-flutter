import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'daos.dart';
import 'seed_data.dart';
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [Accounts, Categories, Transactions, Budgets, RecurringRules],
  daos: [
    AccountsDao,
    CategoriesDao,
    TransactionsDao,
    BudgetsDao,
    RecurringRulesDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  final bool seedOnCreate;
  final DateTime? seedReferenceDate;
  final bool seedHistoricalMonths;

  AppDatabase({
    QueryExecutor? executor,
    this.seedOnCreate = true,
    this.seedReferenceDate,
    bool? seedHistoricalMonths,
  }) : seedHistoricalMonths = seedHistoricalMonths ?? (executor == null),
       super(executor ?? _openConnection()) {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  }

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
      await _createIndexes();
      if (seedOnCreate) {
        await SeedData.seedAll(
          this,
          referenceDate: seedReferenceDate,
          includeHistoricalMonths: seedHistoricalMonths,
        );
      }
    },
    onUpgrade: (Migrator m, int from, int to) async {
      if (from < 2) {
        await _createIndexes();
      }
      if (from < 3) {
        await m.addColumn(recurringRules, recurringRules.anchorDay);
        // Khôi phục ngày gốc từ next_run_date cho các bản ghi cũ không mất dữ liệu
        await customStatement(
          "UPDATE recurring_rules SET anchor_day = CAST(strftime('%d', next_run_date, 'unixepoch', 'localtime') AS INTEGER) WHERE next_run_date IS NOT NULL;",
        );
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  Future<void> _createIndexes() async {
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_transactions_date ON transactions (transaction_date);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_transactions_account ON transactions (account_id);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_budgets_month_year ON budgets (month, year);',
    );
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'expense_manager.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});
