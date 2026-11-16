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

  AppDatabase({
    QueryExecutor? executor,
    this.seedOnCreate = true,
    this.seedReferenceDate,
  }) : super(executor ?? _openConnection()) {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  }

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
      await _createIndexes();
      if (seedOnCreate) {
        await SeedData.seedAll(this, referenceDate: seedReferenceDate);
      }
    },
    onUpgrade: (Migrator m, int from, int to) async {
      if (from < 2) {
        await _createIndexes();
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
