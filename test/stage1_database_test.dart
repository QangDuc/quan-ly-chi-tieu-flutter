import 'package:drift/native.dart';
import 'package:expense_manager/data/database/app_database.dart';
import 'package:expense_manager/data/database/seed_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  final refDate = DateTime(2026, 11, 16);

  setUp(() {
    db = AppDatabase(
      executor: NativeDatabase.memory(),
      seedOnCreate: true,
      seedReferenceDate: refDate,
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('Giai đoạn 1 - Kiểm tra Database Drift, DAO, Seed & Ràng buộc', () {
    test('SeedData khởi tạo đúng 3 ví, danh mục thu/chi riêng biệt, giao dịch và ngân sách mẫu', () async {
      final accounts = await db.accountsDao.getActiveAccounts();
      expect(accounts.length, 3);

      final expenseCategories = await db.categoriesDao.getActiveCategories(
        type: 'expense',
      );
      final incomeCategories = await db.categoriesDao.getActiveCategories(
        type: 'income',
      );
      expect(expenseCategories.length, 7);
      expect(incomeCategories.length, 4);

      final transactions = await db.transactionsDao.getActiveTransactions();
      expect(transactions.length, 6);

      final totalExpense = transactions
          .where((t) => t.type == 'expense')
          .fold<int>(0, (sum, t) => sum + t.amount);
      final totalIncome = transactions
          .where((t) => t.type == 'income')
          .fold<int>(0, (sum, t) => sum + t.amount);
      expect(totalExpense, 6420000);
      expect(totalIncome, 18000000);

      final budgets = await db.budgetsDao.getBudgetsByMonth(11, 2026);
      expect(budgets.length, 4);
      final totalBudget = budgets.fold<int>(0, (sum, b) => sum + b.amountLimit);
      expect(totalBudget, 8000000);
    });

    test('Ví và Danh mục đã có giao dịch khi xóa sẽ chuyển sang lưu trữ (isArchived = true), không mất bản ghi gốc', () async {
      final hasTx = await db.accountsDao.hasTransactionsForAccount(
        SeedData.accountCashId,
      );
      expect(hasTx, isTrue);

      await db.accountsDao.softDeleteOrArchiveAccount(
        SeedData.accountCashId,
        DateTime(2026, 11, 16, 12),
      );

      final row = await db.accountsDao.getAccountById(SeedData.accountCashId);
      expect(row, isNotNull);
      expect(row!.isArchived, isTrue);
      expect(row.deletedAt, isNull);
    });

    test('Xóa mềm và hoàn tác (restore) giao dịch hoạt động đúng', () async {
      await db.transactionsDao.softDeleteTransaction(
        'tx-exp-001',
        DateTime(2026, 11, 16, 12),
      );
      var activeTx = await db.transactionsDao.getActiveTransactions();
      expect(activeTx.length, 5);

      await db.transactionsDao.restoreTransaction(
        'tx-exp-001',
        DateTime(2026, 11, 16, 12, 1),
      );
      activeTx = await db.transactionsDao.getActiveTransactions();
      expect(activeTx.length, 6);
    });

    test(
      'Bảng budgets đảm bảo ràng buộc duy nhất (category_id, month, year)',
      () async {
        expect(
          () => db
              .into(db.budgets)
              .insert(
                BudgetsCompanion.insert(
                  id: 'bud-duplicate-test',
                  categoryId: SeedData.catFoodId,
                  amountLimit: 5000000,
                  month: 11,
                  year: 2026,
                  createdAt: refDate,
                  updatedAt: refDate,
                ),
              ),
          throwsA(isA<SqliteException>()),
        );
      },
    );
  });
}
