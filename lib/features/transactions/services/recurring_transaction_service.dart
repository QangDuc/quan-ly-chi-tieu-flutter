import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import 'package:workmanager/workmanager.dart';

import '../../../data/database/app_database.dart';
import '../../../data/repositories/drift_finance_repository.dart';
import '../../../domain/models/domain_models.dart';
import '../../../domain/repositories/finance_repository.dart';

const String kRecurringTaskUniqueName = 'expense_manager_recurring_task';
const String kRecurringTaskName = 'process_recurring_rules';

@pragma('vm:entry-point')
void recurringCallbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    final db = AppDatabase();
    try {
      final repo = DriftFinanceRepository(db);
      await RecurringTransactionService.processDueRules(
        repository: repo,
        now: DateTime.now(),
      );
      return true;
    } catch (_) {
      return false;
    } finally {
      await db.close();
    }
  });
}

class RecurringTransactionService {
  RecurringTransactionService._();

  /// Khởi tạo Workmanager trên Android để tự động kiểm tra giao dịch định kỳ.
  static Future<void> initializeWorkmanager() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    try {
      await Workmanager().initialize(recurringCallbackDispatcher);
      await Workmanager().registerPeriodicTask(
        kRecurringTaskUniqueName,
        kRecurringTaskName,
        frequency: const Duration(hours: 12),
      );
    } catch (_) {
      // Bỏ qua trong môi trường test hoặc nền tảng không hỗ trợ
    }
  }

  /// Tính ngày chạy tiếp theo dựa trên chu kỳ.
  /// Với chu kỳ hàng tháng (`monthly`), kẹp về ngày cuối tháng và giữ `anchorDay` gốc
  /// (ví dụ: 31/1 -> 28/2 (hoặc 29/2 năm nhuận) -> 31/3).
  static DateTime computeNextRunDate(
    DateTime currentRunDate,
    RecurringFrequency frequency, {
    int? anchorDay,
  }) {
    switch (frequency) {
      case RecurringFrequency.daily:
        return currentRunDate.add(const Duration(days: 1));
      case RecurringFrequency.weekly:
        return currentRunDate.add(const Duration(days: 7));
      case RecurringFrequency.monthly:
        final nextMonthFirst = DateTime(
          currentRunDate.year,
          currentRunDate.month + 1,
          1,
        );
        final maxDaysInNextMonth = DateTime(
          nextMonthFirst.year,
          nextMonthFirst.month + 1,
          0,
        ).day;
        final desiredDay = anchorDay ?? currentRunDate.day;
        final clampedDay = desiredDay > maxDaysInNextMonth
            ? maxDaysInNextMonth
            : desiredDay;

        return DateTime(
          nextMonthFirst.year,
          nextMonthFirst.month,
          clampedDay,
          currentRunDate.hour,
          currentRunDate.minute,
        );
    }
  }

  /// Kiểm tra các quy tắc giao dịch định kỳ đang hoạt động có `nextRunDate <= now`,
  /// tự động sinh giao dịch thật và cập nhật `nextRunDate` sang kỳ tiếp theo.
  /// Nếu ví hoặc danh mục đã archive/xóa thì KHÔNG sinh giao dịch, tự đặt `isActive = false`
  /// và gọi `onRuleDeactivated` để báo người dùng.
  static Future<List<TransactionModel>> processDueRules({
    required FinanceRepository repository,
    required DateTime now,
    void Function(RecurringRuleModel rule, String reason)? onRuleDeactivated,
  }) async {
    final rules = await repository.getActiveRecurringRules();
    final activeAccounts = await repository.getActiveAccounts();
    final activeCategories = await repository.getActiveCategories();

    final activeAccountIds = {for (final a in activeAccounts) a.id};
    final activeCategoryIds = {for (final c in activeCategories) c.id};

    final createdTransactions = <TransactionModel>[];

    for (final rule in rules) {
      if (!rule.isActive || rule.isDeleted) continue;

      final isAccountActive = activeAccountIds.contains(rule.accountId);
      final isCategoryActive =
          rule.categoryId != null &&
          activeCategoryIds.contains(rule.categoryId);

      if (!isAccountActive || !isCategoryActive) {
        final deactivated = RecurringRuleModel(
          id: rule.id,
          type: rule.type,
          amount: rule.amount,
          accountId: rule.accountId,
          categoryId: rule.categoryId,
          note: rule.note,
          frequency: rule.frequency,
          anchorDay: rule.anchorDay,
          nextRunDate: rule.nextRunDate,
          isActive: false,
          createdAt: rule.createdAt,
          updatedAt: now,
        );
        await repository.saveRecurringRule(deactivated);
        final reason = !isAccountActive
            ? 'Ví của quy tắc "${rule.note ?? rule.id}" đã bị xóa hoặc lưu trữ.'
            : 'Danh mục của quy tắc "${rule.note ?? rule.id}" đã bị xóa hoặc lưu trữ.';
        onRuleDeactivated?.call(deactivated, reason);
        continue;
      }

      var nextRun = rule.nextRunDate;
      var changed = false;

      // Bảo vệ vòng lặp tối đa 36 lần để tránh treo nếu ngày quá xa trong quá khứ
      var safetyCounter = 0;
      while (!nextRun.isAfter(now) && safetyCounter < 36) {
        safetyCounter++;
        changed = true;

        final tx = TransactionModel(
          id: const Uuid().v4(),
          type: rule.type,
          amount: rule.amount,
          accountId: rule.accountId,
          categoryId: rule.categoryId,
          transactionDate: nextRun,
          note: rule.note ?? 'Giao dịch định kỳ (${rule.frequency.label})',
          recurringRuleId: rule.id,
          createdAt: now,
          updatedAt: now,
        );

        await repository.saveTransaction(tx);
        createdTransactions.add(tx);
        nextRun = computeNextRunDate(
          nextRun,
          rule.frequency,
          anchorDay: rule.anchorDay,
        );
      }

      if (changed) {
        await repository.saveRecurringRule(
          RecurringRuleModel(
            id: rule.id,
            type: rule.type,
            amount: rule.amount,
            accountId: rule.accountId,
            categoryId: rule.categoryId,
            note: rule.note,
            frequency: rule.frequency,
            anchorDay: rule.anchorDay,
            nextRunDate: nextRun,
            isActive: rule.isActive,
            createdAt: rule.createdAt,
            updatedAt: now,
          ),
        );
      }
    }

    return createdTransactions;
  }
}
