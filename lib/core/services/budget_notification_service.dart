import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../utils/currency_formatter.dart';
import '../../domain/models/domain_models.dart';
import '../../domain/repositories/finance_repository.dart';
import '../../domain/services/finance_calculator.dart';

class BudgetNotificationEvent {
  final String budgetId;
  final String categoryName;
  final int threshold; // 80 hoặc 100
  final String title;
  final String body;

  const BudgetNotificationEvent({
    required this.budgetId,
    required this.categoryName,
    required this.threshold,
    required this.title,
    required this.body,
  });
}

class BudgetNotificationService {
  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  final List<BudgetNotificationEvent> dispatchedEvents = [];

  BudgetNotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  Future<void> initialize() async {
    if (_initialized) return;
    try {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        const androidSettings = AndroidInitializationSettings(
          '@mipmap/ic_launcher',
        );
        const settings = InitializationSettings(android: androidSettings);
        await _plugin.initialize(settings: settings);
        await _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.requestNotificationsPermission();
      }
      _initialized = true;
    } catch (_) {
      // Trong môi trường test hoặc nền tảng không hỗ trợ, bỏ qua lỗi native plugin
    }
  }

  Future<void> _sendNotification({
    required int id,
    required String title,
    required String body,
  }) async {
    await initialize();
    try {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        const androidDetails = AndroidNotificationDetails(
          'budget_alerts_channel',
          'Cảnh báo Ngân sách',
          channelDescription:
              'Thông báo khi chi tiêu chạm ngưỡng 80% và 100% ngân sách',
          importance: Importance.high,
          priority: Priority.high,
        );
        const details = NotificationDetails(android: androidDetails);
        await _plugin.show(
          id: id,
          title: title,
          body: body,
          notificationDetails: details,
        );
      }
    } catch (_) {
      // Bỏ qua trong môi trường unit/widget test
    }
  }

  /// Kiểm tra toàn bộ ngân sách của tháng/năm và gửi thông báo cục bộ ở mốc 80% và 100%.
  /// Đặt lại cờ `notified80` khi tỷ lệ < 80%, `notified100` khi tỷ lệ < 100%.
  Future<List<BudgetNotificationEvent>> checkAndNotifyBudgets({
    required FinanceRepository repository,
    required int month,
    required int year,
  }) async {
    final budgets = await repository.getBudgetsByMonth(month, year);
    final transactions = await repository.getActiveTransactions();
    final categories = await repository.getActiveCategories(
      type: CategoryType.expense,
    );
    final categoryMap = {for (final c in categories) c.id: c};

    final triggered = <BudgetNotificationEvent>[];

    for (final budget in budgets) {
      final cat = categoryMap[budget.categoryId];
      final catName = cat?.name ?? 'Danh mục';
      final progress = FinanceCalculator.calculateCategoryBudgetProgress(
        budget: budget,
        transactions: transactions,
        category: cat,
      );

      var updatedNotified80 = budget.notified80;
      var updatedNotified100 = budget.notified100;

      switch (progress.alertLevel) {
        case BudgetAlertLevel.normal:
          // Dưới 80%: đặt lại cả 2 cờ về false
          updatedNotified80 = false;
          updatedNotified100 = false;
        case BudgetAlertLevel.warning80:
          // Từ 80% đến dưới 100%: đặt lại cờ 100% về false
          updatedNotified100 = false;
          if (!budget.notified80) {
            final title = 'Cảnh báo ngân sách $catName (80%)';
            final body =
                'Đã chi ${CurrencyFormatter.formatVnd(progress.spentAmount)} / ${CurrencyFormatter.formatVnd(budget.amountLimit)} (${progress.usagePercentage}%).';

            final event = BudgetNotificationEvent(
              budgetId: budget.id,
              categoryName: catName,
              threshold: 80,
              title: title,
              body: body,
            );
            triggered.add(event);
            dispatchedEvents.add(event);
            await _sendNotification(
              id: budget.id.hashCode ^ 80,
              title: title,
              body: body,
            );
            updatedNotified80 = true;
          }
        case BudgetAlertLevel.danger100:
          if (!budget.notified100) {
            final title = 'Vượt ngân sách $catName (100%)';
            final body = progress.overrunAmount > 0
                ? 'Đã chi ${CurrencyFormatter.formatVnd(progress.spentAmount)} / ${CurrencyFormatter.formatVnd(budget.amountLimit)} (Vượt ${CurrencyFormatter.formatVnd(progress.overrunAmount)}).'
                : 'Đã chạm 100% hạn mức ${CurrencyFormatter.formatVnd(budget.amountLimit)}.';

            final event = BudgetNotificationEvent(
              budgetId: budget.id,
              categoryName: catName,
              threshold: 100,
              title: title,
              body: body,
            );
            triggered.add(event);
            dispatchedEvents.add(event);
            await _sendNotification(
              id: budget.id.hashCode ^ 100,
              title: title,
              body: body,
            );
            updatedNotified80 = true;
            updatedNotified100 = true;
          }
      }

      if (updatedNotified80 != budget.notified80 ||
          updatedNotified100 != budget.notified100) {
        await repository.saveBudget(
          BudgetModel(
            id: budget.id,
            categoryId: budget.categoryId,
            amountLimit: budget.amountLimit,
            month: budget.month,
            year: budget.year,
            notified80: updatedNotified80,
            notified100: updatedNotified100,
            createdAt: budget.createdAt,
            updatedAt: DateTime.now(),
          ),
        );
      }
    }

    return triggered;
  }
}

final budgetNotificationServiceProvider = Provider<BudgetNotificationService>((
  ref,
) {
  return BudgetNotificationService();
});
