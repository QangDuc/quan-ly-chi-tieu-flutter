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

  /// Khởi tạo danh mục mặc định và dữ liệu mẫu chuẩn cho kiểm thử nghiệp vụ.
  /// Khi `includeHistoricalMonths = true` (ứng dụng chạy thực tế), hệ thống tự động
  /// bổ sung thêm 6 tháng lịch sử liền trước (ví dụ Tháng 6 -> Tháng 11 cùng Tháng 12 hiện tại)
  /// để biểu đồ 6 tháng, so sánh tháng trước và báo cáo năm đầy đủ, đồng thời vẫn bảo toàn
  /// đúng số dư 3 ví chuẩn (1.200.000 + 15.450.000 + 8.200.000 = 24.850.000 ₫).
  static Future<void> seedAll(
    AppDatabase db, {
    DateTime? referenceDate,
    bool includeHistoricalMonths = false,
  }) async {
    final now = referenceDate ?? DateTime.now();
    final currentMonth = now.month;
    final currentYear = now.year;
    final baseCreated = includeHistoricalMonths
        ? DateTime(currentYear, currentMonth - 6, 1, 8, 0)
        : DateTime(currentYear, currentMonth, 1, 8, 0);

    int clampCurrentDay(int preferredDay) {
      if (!includeHistoricalMonths) return preferredDay;
      final maxDay = now.day.clamp(1, 28);
      return preferredDay <= maxDay ? preferredDay : maxDay;
    }

    await db.transaction(() async {
      // Tạo trước danh sách giao dịch mẫu để tính ngược initialBalance chính xác
      final sampleTransactions = <TransactionsCompanion>[];
      final sampleBudgets = <BudgetsCompanion>[];
      final netByAccount = <String, int>{
        accountCashId: 0,
        accountBankId: 0,
        accountEwalletId: 0,
      };

      void addTx({
        required String id,
        required String type,
        required int amount,
        required String accountId,
        String? toAccountId,
        String? categoryId,
        required DateTime date,
        required String note,
        required DateTime createdAt,
      }) {
        sampleTransactions.add(
          TransactionsCompanion.insert(
            id: id,
            type: type,
            amount: amount,
            accountId: accountId,
            toAccountId: Value(toAccountId),
            categoryId: Value(categoryId),
            transactionDate: date,
            note: Value(note),
            createdAt: createdAt,
            updatedAt: createdAt,
          ),
        );
        if (type == 'income') {
          netByAccount[accountId] = (netByAccount[accountId] ?? 0) + amount;
        } else if (type == 'expense') {
          netByAccount[accountId] = (netByAccount[accountId] ?? 0) - amount;
        } else if (type == 'transfer') {
          netByAccount[accountId] = (netByAccount[accountId] ?? 0) - amount;
          if (toAccountId != null) {
            netByAccount[toAccountId] =
                (netByAccount[toAccountId] ?? 0) + amount;
          }
        }
      }

      if (includeHistoricalMonths) {
        // 6 tháng lịch sử liền trước (ví dụ Tháng 6 -> Tháng 11/2026 khi hiện tại là Tháng 12/2026)
        final historicalProfiles = [
          (
            monthsAgo: 6,
            salary: 12000000,
            bonus: 2200000,
            food: 2550000,
            transport: 1350000,
            bills: 4950000,
            extraExp: 2400000,
            extraCat: catEducationId,
            extraNote: 'Học phí khóa kỹ năng & sách',
            shopping: 1200000,
            ent: 950000,
            transferToCash: 4000000,
          ),
          (
            monthsAgo: 5,
            salary: 12500000,
            bonus: 2800000,
            food: 2800000,
            transport: 1450000,
            bills: 5100000,
            extraExp: 2950000,
            extraCat: catHealthId,
            extraNote: 'Khám sức khỏe định kỳ & thuốc',
            shopping: 1450000,
            ent: 1150000,
            transferToCash: 4300000,
          ),
          (
            monthsAgo: 4,
            salary: 12500000,
            bonus: 3000000,
            food: 2650000,
            transport: 1300000,
            bills: 5050000,
            extraExp: 2850000,
            extraCat: catEducationId,
            extraNote: 'Đăng ký khóa học ngoại ngữ',
            shopping: 1550000,
            ent: 1250000,
            transferToCash: 4050000,
          ),
          (
            monthsAgo: 3,
            salary: 13000000,
            bonus: 2500000,
            food: 2900000,
            transport: 1500000,
            bills: 5250000,
            extraExp: 3100000,
            extraCat: catHealthId,
            extraNote: 'Bảo hiểm & chăm sóc sức khỏe',
            shopping: 1350000,
            ent: 1050000,
            transferToCash: 4450000,
          ),
          (
            monthsAgo: 2,
            salary: 13000000,
            bonus: 3400000,
            food: 3050000,
            transport: 1550000,
            bills: 5300000,
            extraExp: 2700000,
            extraCat: catEducationId,
            extraNote: 'Tài liệu chuyên ngành & chứng chỉ',
            shopping: 1850000,
            ent: 1350000,
            transferToCash: 4650000,
          ),
          (
            monthsAgo: 1,
            salary: 13200000,
            bonus: 3100000,
            food: 2750000,
            transport: 1450000,
            bills: 5150000,
            extraExp: 3250000,
            extraCat: catHealthId,
            extraNote: 'Gói tập thể thao & khám định kỳ',
            shopping: 1650000,
            ent: 1200000,
            transferToCash: 4250000,
          ),
        ];

        for (final p in historicalProfiles) {
          final targetDate = DateTime(currentYear, currentMonth - p.monthsAgo);
          final y = targetDate.year;
          final m = targetDate.month;
          final keyPrefix = '${y}_${m.toString().padLeft(2, '0')}';

          addTx(
            id: 'tx-hist-$keyPrefix-inc-sal',
            type: 'income',
            amount: p.salary,
            accountId: accountBankId,
            categoryId: catSalaryId,
            date: DateTime(y, m, 5, 9, 0),
            note: 'Lương tháng $m/$y',
            createdAt: DateTime(y, m, 5, 9, 0),
          );
          addTx(
            id: 'tx-hist-$keyPrefix-inc-bon',
            type: 'income',
            amount: p.bonus,
            accountId: accountEwalletId,
            categoryId: p.monthsAgo.isEven ? catBonusId : catInvestmentId,
            date: DateTime(y, m, 12, 10, 30),
            note: p.monthsAgo.isEven
                ? 'Thưởng hiệu suất tháng $m'
                : 'Lãi tiết kiệm & đầu tư tháng $m',
            createdAt: DateTime(y, m, 12, 10, 30),
          );
          addTx(
            id: 'tx-hist-$keyPrefix-trf-cash',
            type: 'transfer',
            amount: p.transferToCash,
            accountId: accountBankId,
            toAccountId: accountCashId,
            date: DateTime(y, m, 6, 11, 0),
            note: 'Rút tiền mặt chi tiêu tháng $m',
            createdAt: DateTime(y, m, 6, 11, 0),
          );
          addTx(
            id: 'tx-hist-$keyPrefix-exp-food',
            type: 'expense',
            amount: p.food,
            accountId: accountCashId,
            categoryId: catFoodId,
            date: DateTime(y, m, 14, 12, 30),
            note: 'Ăn uống & đi chợ tháng $m',
            createdAt: DateTime(y, m, 14, 12, 30),
          );
          addTx(
            id: 'tx-hist-$keyPrefix-exp-trp',
            type: 'expense',
            amount: p.transport,
            accountId: accountCashId,
            categoryId: catTransportId,
            date: DateTime(y, m, 17, 8, 20),
            note: 'Xăng xe, gửi xe & đi lại tháng $m',
            createdAt: DateTime(y, m, 17, 8, 20),
          );
          addTx(
            id: 'tx-hist-$keyPrefix-exp-bill',
            type: 'expense',
            amount: p.bills,
            accountId: accountBankId,
            categoryId: catBillsId,
            date: DateTime(y, m, 18, 16, 0),
            note: 'Tiền nhà, điện nước & internet tháng $m',
            createdAt: DateTime(y, m, 18, 16, 0),
          );
          addTx(
            id: 'tx-hist-$keyPrefix-exp-ext',
            type: 'expense',
            amount: p.extraExp,
            accountId: accountBankId,
            categoryId: p.extraCat,
            date: DateTime(y, m, 20, 15, 0),
            note: p.extraNote,
            createdAt: DateTime(y, m, 20, 15, 0),
          );
          addTx(
            id: 'tx-hist-$keyPrefix-exp-shop',
            type: 'expense',
            amount: p.shopping,
            accountId: accountEwalletId,
            categoryId: catShoppingId,
            date: DateTime(y, m, 22, 19, 15),
            note: 'Mua sắm đồ dùng cá nhân tháng $m',
            createdAt: DateTime(y, m, 22, 19, 15),
          );
          addTx(
            id: 'tx-hist-$keyPrefix-exp-ent',
            type: 'expense',
            amount: p.ent,
            accountId: accountEwalletId,
            categoryId: catEntertainmentId,
            date: DateTime(y, m, 25, 20, 0),
            note: 'Xem phim, cà phê & giải trí tháng $m',
            createdAt: DateTime(y, m, 25, 20, 0),
          );

          final budCreated = DateTime(y, m, 1, 8, 0);
          sampleBudgets.addAll([
            BudgetsCompanion.insert(
              id: 'bud-$keyPrefix-food',
              categoryId: catFoodId,
              amountLimit: 3000000,
              month: m,
              year: y,
              createdAt: budCreated,
              updatedAt: budCreated,
            ),
            BudgetsCompanion.insert(
              id: 'bud-$keyPrefix-transport',
              categoryId: catTransportId,
              amountLimit: 1800000,
              month: m,
              year: y,
              createdAt: budCreated,
              updatedAt: budCreated,
            ),
            BudgetsCompanion.insert(
              id: 'bud-$keyPrefix-entertainment',
              categoryId: catEntertainmentId,
              amountLimit: 1200000,
              month: m,
              year: y,
              createdAt: budCreated,
              updatedAt: budCreated,
            ),
            BudgetsCompanion.insert(
              id: 'bud-$keyPrefix-bills',
              categoryId: catBillsId,
              amountLimit: 5500000,
              month: m,
              year: y,
              createdAt: budCreated,
              updatedAt: budCreated,
            ),
          ]);
        }
      }

      // Giao dịch mẫu trong tháng hiện tại (bộ số chuẩn)
      // Tổng thu = 12.000.000 + 6.000.000 = 18.000.000
      // Tổng chi = 2.568.000 + 1.605.000 + 1.284.000 + 963.000 = 6.420.000
      addTx(
        id: 'tx-inc-001',
        type: 'income',
        amount: 12000000,
        accountId: accountBankId,
        categoryId: catSalaryId,
        date: DateTime(
          currentYear,
          currentMonth,
          includeHistoricalMonths ? clampCurrentDay(1) : 5,
          9,
          0,
        ),
        note: 'Lương tháng',
        createdAt: DateTime(currentYear, currentMonth, 1, 9, 0),
      );
      addTx(
        id: 'tx-inc-002',
        type: 'income',
        amount: 6000000,
        accountId: accountEwalletId,
        categoryId: catBonusId,
        date: DateTime(
          currentYear,
          currentMonth,
          includeHistoricalMonths ? clampCurrentDay(2) : 10,
          10,
          0,
        ),
        note: 'Thưởng dự án',
        createdAt: DateTime(currentYear, currentMonth, 1, 10, 0),
      );
      addTx(
        id: 'tx-exp-001',
        type: 'expense',
        amount: 2568000,
        accountId: accountCashId,
        categoryId: catFoodId,
        date: DateTime(
          currentYear,
          currentMonth,
          includeHistoricalMonths ? clampCurrentDay(2) : 12,
          12,
          30,
        ),
        note: 'Ăn uống trong tháng',
        createdAt: DateTime(currentYear, currentMonth, 1, 11, 0),
      );
      addTx(
        id: 'tx-exp-002',
        type: 'expense',
        amount: 1605000,
        accountId: accountCashId,
        categoryId: catTransportId,
        date: DateTime(
          currentYear,
          currentMonth,
          includeHistoricalMonths ? clampCurrentDay(3) : 13,
          8,
          15,
        ),
        note: 'Xăng xe và đi lại',
        createdAt: DateTime(currentYear, currentMonth, 1, 12, 0),
      );
      addTx(
        id: 'tx-exp-003',
        type: 'expense',
        amount: 1284000,
        accountId: accountEwalletId,
        categoryId: catEntertainmentId,
        date: DateTime(
          currentYear,
          currentMonth,
          includeHistoricalMonths ? clampCurrentDay(3) : 14,
          20,
          0,
        ),
        note: 'Xem phim, giải trí cuối tuần',
        createdAt: DateTime(currentYear, currentMonth, 1, 13, 0),
      );
      addTx(
        id: 'tx-exp-004',
        type: 'expense',
        amount: 963000,
        accountId: accountBankId,
        categoryId: catBillsId,
        date: DateTime(
          currentYear,
          currentMonth,
          includeHistoricalMonths ? clampCurrentDay(4) : 15,
          16,
          0,
        ),
        note: 'Hóa đơn điện nước, internet',
        createdAt: DateTime(currentYear, currentMonth, 1, 14, 0),
      );

      // 1. Seed 3 Ví mẫu sao cho số dư cuối cùng luôn chính xác:
      // - Tiền mặt: 1.200.000, Ngân hàng: 15.450.000, Ví điện tử: 8.200.000
      // Tổng số dư = 24.850.000 ₫
      final cashInitial = 1200000 - (netByAccount[accountCashId] ?? 0);
      final bankInitial = 15450000 - (netByAccount[accountBankId] ?? 0);
      final ewalletInitial = 8200000 - (netByAccount[accountEwalletId] ?? 0);

      final sampleAccounts = [
        AccountsCompanion.insert(
          id: accountCashId,
          name: 'Tiền mặt',
          type: 'cash',
          initialBalance: Value(cashInitial),
          colorValue: 0xFF0F7B5F,
          iconCode: 0xe041, // Icons.account_balance_wallet
          createdAt: baseCreated,
          updatedAt: baseCreated,
        ),
        AccountsCompanion.insert(
          id: accountBankId,
          name: 'Ngân hàng',
          type: 'bank',
          initialBalance: Value(bankInitial),
          colorValue: 0xFF1D4ED8,
          iconCode: 0xe040, // Icons.account_balance
          createdAt: baseCreated.add(const Duration(minutes: 1)),
          updatedAt: baseCreated.add(const Duration(minutes: 1)),
        ),
        AccountsCompanion.insert(
          id: accountEwalletId,
          name: 'Ví điện tử',
          type: 'ewallet',
          initialBalance: Value(ewalletInitial),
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

      // 3. Lưu toàn bộ giao dịch mẫu (Lịch sử 6 tháng + Tháng hiện tại)
      for (final tx in sampleTransactions) {
        await db.transactionsDao.upsertTransaction(tx);
      }

      // 4. Seed Ngân sách mẫu trong tháng hiện tại:
      // Ăn uống: 3.000.000, Di chuyển: 2.000.000, Giải trí: 1.000.000, Hóa đơn: 2.000.000
      // Tổng ngân sách = 8.000.000, đã chi = 6.420.000 -> còn lại = 1.580.000
      final currentBudCreated = DateTime(currentYear, currentMonth, 1, 8, 0);
      sampleBudgets.addAll([
        BudgetsCompanion.insert(
          id: 'bud-food-001',
          categoryId: catFoodId,
          amountLimit: 3000000,
          month: currentMonth,
          year: currentYear,
          createdAt: currentBudCreated,
          updatedAt: currentBudCreated,
        ),
        BudgetsCompanion.insert(
          id: 'bud-transport-002',
          categoryId: catTransportId,
          amountLimit: 2000000,
          month: currentMonth,
          year: currentYear,
          createdAt: currentBudCreated.add(const Duration(minutes: 1)),
          updatedAt: currentBudCreated.add(const Duration(minutes: 1)),
        ),
        BudgetsCompanion.insert(
          id: 'bud-entertainment-003',
          categoryId: catEntertainmentId,
          amountLimit: 1000000,
          month: currentMonth,
          year: currentYear,
          createdAt: currentBudCreated.add(const Duration(minutes: 2)),
          updatedAt: currentBudCreated.add(const Duration(minutes: 2)),
        ),
        BudgetsCompanion.insert(
          id: 'bud-bills-004',
          categoryId: catBillsId,
          amountLimit: 2000000,
          month: currentMonth,
          year: currentYear,
          createdAt: currentBudCreated.add(const Duration(minutes: 3)),
          updatedAt: currentBudCreated.add(const Duration(minutes: 3)),
        ),
      ]);

      for (final budget in sampleBudgets) {
        await db.budgetsDao.upsertBudget(budget);
      }
    });
  }
}
