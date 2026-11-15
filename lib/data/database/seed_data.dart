import 'package:drift/drift.dart';

import 'app_database.dart';

class SeedData {
  SeedData._();

  // ID cố định cho 3 ví mẫu
  static const String accountCashId = 'acc-cash-001';
  static const String accountBankId = 'acc-bank-002';
  static const String accountEwalletId = 'acc-ewallet-003';

  // ID cố định cho danh mục CHI mặc định
  static const String catFoodId = 'cat-exp-food';
  static const String catTransportId = 'cat-exp-transport';
  static const String catEntertainmentId = 'cat-exp-entertainment';
  static const String catBillsId = 'cat-exp-bills';
  static const String catShoppingId = 'cat-exp-shopping';
  static const String catHealthId = 'cat-exp-health';
  static const String catEducationId = 'cat-exp-education';

  // ID cố định cho danh mục THU mặc định
  static const String catSalaryId = 'cat-inc-salary';
  static const String catBonusId = 'cat-inc-bonus';
  static const String catInvestmentId = 'cat-inc-investment';
  static const String catOtherIncomeId = 'cat-inc-other';

  /// Khởi tạo danh mục mặc định và dữ liệu mẫu chuẩn cho kiểm thử nghiệp vụ
  static Future<void> seedAll(AppDatabase db, {DateTime? referenceDate}) async {
    final now = referenceDate ?? DateTime.now();
    final currentMonth = now.month;
    final currentYear = now.year;
    final baseCreated = DateTime(currentYear, currentMonth, 1, 8, 0);

    await db.transaction(() async {
      // 1. Seed 3 Ví mẫu
      // Số dư sau giao dịch trong tháng:
      // - Tiền mặt: 5.373.000 - (2.568.000 + 1.605.000) = 1.200.000
      // - Ngân hàng: 4.413.000 + 12.000.000 - 963.000 = 15.450.000
      // - Ví điện tử: 3.484.000 + 6.000.000 - 1.284.000 = 8.200.000
      // Tổng số dư = 1.200.000 + 15.450.000 + 8.200.000 = 24.850.000
      final sampleAccounts = [
        AccountsCompanion.insert(
          id: accountCashId,
          name: 'Tiền mặt',
          type: 'cash',
          initialBalance: const Value(5373000),
          colorValue: 0xFF0F7B5F,
          iconCode: 0xe041, // Icons.account_balance_wallet
          createdAt: baseCreated,
          updatedAt: baseCreated,
        ),
        AccountsCompanion.insert(
          id: accountBankId,
          name: 'Ngân hàng',
          type: 'bank',
          initialBalance: const Value(4413000),
          colorValue: 0xFF1D4ED8,
          iconCode: 0xe040, // Icons.account_balance
          createdAt: baseCreated.add(const Duration(minutes: 1)),
          updatedAt: baseCreated.add(const Duration(minutes: 1)),
        ),
        AccountsCompanion.insert(
          id: accountEwalletId,
          name: 'Ví điện tử',
          type: 'ewallet',
          initialBalance: const Value(3484000),
          colorValue: 0xFFA16207,
          iconCode: 0xe4a1, // Icons.phone_android
          createdAt: baseCreated.add(const Duration(minutes: 2)),
          updatedAt: baseCreated.add(const Duration(minutes: 2)),
        ),
      ];

      for (final acc in sampleAccounts) {
        await db.accountsDao.upsertAccount(acc);
      }

      // 2. Seed Danh mục CHI ('expense') và THU ('income') riêng biệt
      final defaultCategories = [
        // Danh mục Chi
        CategoriesCompanion.insert(
          id: catFoodId,
          name: 'Ăn uống',
          type: 'expense',
          colorValue: 0xFFC2410C,
          iconCode: 0xe532, // Icons.restaurant
          isDefault: const Value(true),
          createdAt: baseCreated,
          updatedAt: baseCreated,
        ),
        CategoriesCompanion.insert(
          id: catTransportId,
          name: 'Di chuyển',
          type: 'expense',
          colorValue: 0xFF1D4ED8,
          iconCode: 0xe1d7, // Icons.directions_car
          isDefault: const Value(true),
          createdAt: baseCreated.add(const Duration(minutes: 1)),
          updatedAt: baseCreated.add(const Duration(minutes: 1)),
        ),
        CategoriesCompanion.insert(
          id: catEntertainmentId,
          name: 'Giải trí',
          type: 'expense',
          colorValue: 0xFFA16207,
          iconCode: 0xe40f, // Icons.movie
          isDefault: const Value(true),
          createdAt: baseCreated.add(const Duration(minutes: 2)),
          updatedAt: baseCreated.add(const Duration(minutes: 2)),
        ),
        CategoriesCompanion.insert(
          id: catBillsId,
          name: 'Hóa đơn',
          type: 'expense',
          colorValue: 0xFF0F7B5F,
          iconCode: 0xe50c, // Icons.receipt_long
          isDefault: const Value(true),
          createdAt: baseCreated.add(const Duration(minutes: 3)),
          updatedAt: baseCreated.add(const Duration(minutes: 3)),
        ),
        CategoriesCompanion.insert(
          id: catShoppingId,
          name: 'Mua sắm',
          type: 'expense',
          colorValue: 0xFF7C3AED,
          iconCode: 0xe59c, // Icons.shopping_bag
          isDefault: const Value(true),
          createdAt: baseCreated.add(const Duration(minutes: 4)),
          updatedAt: baseCreated.add(const Duration(minutes: 4)),
        ),
        CategoriesCompanion.insert(
          id: catHealthId,
          name: 'Sức khỏe',
          type: 'expense',
          colorValue: 0xFFDC2626,
          iconCode: 0xe3f3, // Icons.medical_services
          isDefault: const Value(true),
          createdAt: baseCreated.add(const Duration(minutes: 5)),
          updatedAt: baseCreated.add(const Duration(minutes: 5)),
        ),
        CategoriesCompanion.insert(
          id: catEducationId,
          name: 'Giáo dục',
          type: 'expense',
          colorValue: 0xFF0284C7,
          iconCode: 0xe559, // Icons.school
          isDefault: const Value(true),
          createdAt: baseCreated.add(const Duration(minutes: 6)),
          updatedAt: baseCreated.add(const Duration(minutes: 6)),
        ),
        // Danh mục Thu
        CategoriesCompanion.insert(
          id: catSalaryId,
          name: 'Lương',
          type: 'income',
          colorValue: 0xFF0F7B5F,
          iconCode: 0xe482, // Icons.payments
          isDefault: const Value(true),
          createdAt: baseCreated.add(const Duration(minutes: 7)),
          updatedAt: baseCreated.add(const Duration(minutes: 7)),
        ),
        CategoriesCompanion.insert(
          id: catBonusId,
          name: 'Thưởng',
          type: 'income',
          colorValue: 0xFF15803D,
          iconCode: 0xe13e, // Icons.card_giftcard
          isDefault: const Value(true),
          createdAt: baseCreated.add(const Duration(minutes: 8)),
          updatedAt: baseCreated.add(const Duration(minutes: 8)),
        ),
        CategoriesCompanion.insert(
          id: catInvestmentId,
          name: 'Đầu tư',
          type: 'income',
          colorValue: 0xFF1D4ED8,
          iconCode: 0xe67f, // Icons.trending_up
          isDefault: const Value(true),
          createdAt: baseCreated.add(const Duration(minutes: 9)),
          updatedAt: baseCreated.add(const Duration(minutes: 9)),
        ),
        CategoriesCompanion.insert(
          id: catOtherIncomeId,
          name: 'Thu nhập khác',
          type: 'income',
          colorValue: 0xFFA16207,
          iconCode: 0xe047, // Icons.attach_money
          isDefault: const Value(true),
          createdAt: baseCreated.add(const Duration(minutes: 10)),
          updatedAt: baseCreated.add(const Duration(minutes: 10)),
        ),
      ];

      for (final cat in defaultCategories) {
        await db.categoriesDao.upsertCategory(cat);
      }

      // 3. Seed Giao dịch mẫu trong tháng
      // Tổng thu = 12.000.000 + 6.000.000 = 18.000.000
      // Tổng chi = 2.568.000 + 1.605.000 + 1.284.000 + 963.000 = 6.420.000
      final sampleTransactions = [
        TransactionsCompanion.insert(
          id: 'tx-inc-001',
          type: 'income',
          amount: 12000000,
          accountId: accountBankId,
          categoryId: const Value(catSalaryId),
          transactionDate: DateTime(currentYear, currentMonth, 5, 9, 0),
          note: const Value('Lương tháng'),
          createdAt: baseCreated.add(const Duration(hours: 1)),
          updatedAt: baseCreated.add(const Duration(hours: 1)),
        ),
        TransactionsCompanion.insert(
          id: 'tx-inc-002',
          type: 'income',
          amount: 6000000,
          accountId: accountEwalletId,
          categoryId: const Value(catBonusId),
          transactionDate: DateTime(currentYear, currentMonth, 10, 10, 0),
          note: const Value('Thưởng dự án'),
          createdAt: baseCreated.add(const Duration(hours: 2)),
          updatedAt: baseCreated.add(const Duration(hours: 2)),
        ),
        TransactionsCompanion.insert(
          id: 'tx-exp-001',
          type: 'expense',
          amount: 2568000,
          accountId: accountCashId,
          categoryId: const Value(catFoodId),
          transactionDate: DateTime(currentYear, currentMonth, 12, 12, 30),
          note: const Value('Ăn uống trong tháng'),
          createdAt: baseCreated.add(const Duration(hours: 3)),
          updatedAt: baseCreated.add(const Duration(hours: 3)),
        ),
        TransactionsCompanion.insert(
          id: 'tx-exp-002',
          type: 'expense',
          amount: 1605000,
          accountId: accountCashId,
          categoryId: const Value(catTransportId),
          transactionDate: DateTime(currentYear, currentMonth, 13, 8, 15),
          note: const Value('Xăng xe và đi lại'),
          createdAt: baseCreated.add(const Duration(hours: 4)),
          updatedAt: baseCreated.add(const Duration(hours: 4)),
        ),
        TransactionsCompanion.insert(
          id: 'tx-exp-003',
          type: 'expense',
          amount: 1284000,
          accountId: accountEwalletId,
          categoryId: const Value(catEntertainmentId),
          transactionDate: DateTime(currentYear, currentMonth, 14, 20, 0),
          note: const Value('Xem phim, giải trí cuối tuần'),
          createdAt: baseCreated.add(const Duration(hours: 5)),
          updatedAt: baseCreated.add(const Duration(hours: 5)),
        ),
        TransactionsCompanion.insert(
          id: 'tx-exp-004',
          type: 'expense',
          amount: 963000,
          accountId: accountBankId,
          categoryId: const Value(catBillsId),
          transactionDate: DateTime(currentYear, currentMonth, 15, 16, 0),
          note: const Value('Hóa đơn điện nước, internet'),
          createdAt: baseCreated.add(const Duration(hours: 6)),
          updatedAt: baseCreated.add(const Duration(hours: 6)),
        ),
      ];

      for (final tx in sampleTransactions) {
        await db.transactionsDao.upsertTransaction(tx);
      }

      // 4. Seed Ngân sách mẫu trong tháng:
      // Ăn uống: 3.000.000, Di chuyển: 2.000.000, Giải trí: 1.000.000, Hóa đơn: 2.000.000
      // Tổng ngân sách = 8.000.000, đã chi = 6.420.000 -> còn lại = 1.580.000
      final sampleBudgets = [
        BudgetsCompanion.insert(
          id: 'bud-food-001',
          categoryId: catFoodId,
          amountLimit: 3000000,
          month: currentMonth,
          year: currentYear,
          createdAt: baseCreated,
          updatedAt: baseCreated,
        ),
        BudgetsCompanion.insert(
          id: 'bud-transport-002',
          categoryId: catTransportId,
          amountLimit: 2000000,
          month: currentMonth,
          year: currentYear,
          createdAt: baseCreated.add(const Duration(minutes: 1)),
          updatedAt: baseCreated.add(const Duration(minutes: 1)),
        ),
        BudgetsCompanion.insert(
          id: 'bud-entertainment-003',
          categoryId: catEntertainmentId,
          amountLimit: 1000000,
          month: currentMonth,
          year: currentYear,
          createdAt: baseCreated.add(const Duration(minutes: 2)),
          updatedAt: baseCreated.add(const Duration(minutes: 2)),
        ),
        BudgetsCompanion.insert(
          id: 'bud-bills-004',
          categoryId: catBillsId,
          amountLimit: 2000000,
          month: currentMonth,
          year: currentYear,
          createdAt: baseCreated.add(const Duration(minutes: 3)),
          updatedAt: baseCreated.add(const Duration(minutes: 3)),
        ),
      ];

      for (final budget in sampleBudgets) {
        await db.budgetsDao.upsertBudget(budget);
      }
    });
  }
}
