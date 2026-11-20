import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/providers/finance_providers.dart';
import '../../../core/services/budget_notification_service.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/state_widgets.dart';
import '../../../data/repositories/drift_finance_repository.dart';
import '../../../domain/models/domain_models.dart';
import '../../../domain/services/finance_calculator.dart';
import '../../cloud_sync/services/supabase_sync_service.dart';

class BudgetsScreen extends ConsumerStatefulWidget {
  const BudgetsScreen({super.key});

  @override
  ConsumerState<BudgetsScreen> createState() => _BudgetsScreenState();
}

class _BudgetsScreenState extends ConsumerState<BudgetsScreen> {
  int? _selectedMonth;
  int? _selectedYear;

  int _daysInMonth(int year, int month) {
    return DateTime(year, month + 1, 0).day;
  }

  void _changeMonth(int delta, DateTime refDate) {
    final currentM = _selectedMonth ?? refDate.month;
    final currentY = _selectedYear ?? refDate.year;
    final next = DateTime(currentY, currentM + delta, 1);
    setState(() {
      _selectedMonth = next.month;
      _selectedYear = next.year;
    });
  }

  Color _alertColor(BuildContext context, BudgetAlertLevel level) {
    switch (level) {
      case BudgetAlertLevel.normal:
        return AppColors.incomeFor(context);
      case BudgetAlertLevel.warning80:
        return AppColors.warningFor(context);
      case BudgetAlertLevel.danger100:
        return AppColors.expenseFor(context);
    }
  }

  String _alertLabel(BudgetProgress item) {
    switch (item.alertLevel) {
      case BudgetAlertLevel.normal:
        return 'Đã dùng ${item.usagePercentage}%';
      case BudgetAlertLevel.warning80:
        return 'Đã dùng ${item.usagePercentage}% • Cảnh báo';
      case BudgetAlertLevel.danger100:
        return item.overrunAmount > 0
            ? 'Đã dùng ${item.usagePercentage}% • Vượt hạn mức'
            : 'Đã dùng ${item.usagePercentage}% • Chạm 100%';
    }
  }

  @override
  Widget build(BuildContext context) {
    final refDate = ref.watch(currentReferenceDateProvider);
    final month = _selectedMonth ?? refDate.month;
    final year = _selectedYear ?? refDate.year;

    final budgetsAsync = ref.watch(
      budgetsByMonthStreamProvider((month: month, year: year)),
    );
    final transactionsAsync = ref.watch(activeTransactionsStreamProvider);
    final categoriesAsync = ref.watch(activeCategoriesStreamProvider);

    final allCategories = categoriesAsync.value ?? const <CategoryModel>[];
    final expenseCategories = allCategories
        .where((c) => c.type == CategoryType.expense)
        .toList();
    final categoryMap = {for (final c in expenseCategories) c.id: c};

    final transactions = transactionsAsync.value ?? const <TransactionModel>[];
    final budgets = budgetsAsync.value ?? const <BudgetModel>[];

    final summary = FinanceCalculator.calculateMonthlyBudgetSummary(
      budgets: budgets,
      transactions: transactions,
      month: month,
      year: year,
    );

    final totalDays = _daysInMonth(year, month);
    final int daysElapsed;
    if (year == refDate.year && month == refDate.month) {
      daysElapsed = refDate.day;
    } else if (DateTime(
      year,
      month,
    ).isBefore(DateTime(refDate.year, refDate.month))) {
      daysElapsed = totalDays;
    } else {
      daysElapsed = 0;
    }

    final forecast = FinanceCalculator.calculateBudgetForecast(
      spentSoFar: summary.totalSpent,
      budgetLimit: summary.totalLimit,
      daysElapsed: daysElapsed,
      daysInMonth: totalDays,
    );

    final progressItems = budgets
        .map(
          (b) => FinanceCalculator.calculateCategoryBudgetProgress(
            budget: b,
            transactions: transactions,
            category: categoryMap[b.categoryId],
          ),
        )
        .toList();

    final locale = ref.watch(appLocaleProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.budgetsTitle(locale)),
        actions: [
          IconButton(
            tooltip: 'Tháng trước',
            onPressed: () => _changeMonth(-1, refDate),
            icon: const Icon(Icons.chevron_left),
          ),
          Center(
            child: Text(
              'Tháng $month/$year',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
          ),
          IconButton(
            tooltip: 'Tháng sau',
            onPressed: () => _changeMonth(1, refDate),
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
      body: budgetsAsync.hasError
          ? ErrorState(
              message: 'Lỗi tải dữ liệu ngân sách.',
              onRetry: () => ref.invalidate(
                budgetsByMonthStreamProvider((month: month, year: year)),
              ),
            )
          : budgetsAsync.isLoading || transactionsAsync.isLoading
          ? const LoadingPlaceholder()
          : ListView(
              key: const PageStorageKey<String>('budgets_scroll'),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                104,
              ),
              children: [
                // 1. Thẻ tổng quan Ngân sách còn lại (Hero Emerald Gradient)
                HeroBalanceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        summary.totalRemaining >= 0
                            ? 'Ngân sách còn lại'
                            : 'Đã vượt tổng ngân sách',
                        style: const TextStyle(
                          color: AppColors.onBalanceCardMuted,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        CurrencyFormatter.formatVnd(
                          summary.totalRemaining.abs(),
                        ),
                        key: const Key('budget_remaining_text'),
                        style: AppTheme.tabularStyle(
                          Theme.of(context).textTheme.headlineMedium,
                        ).copyWith(color: AppColors.onBalanceCard),
                      ),
                      if (summary.totalLimit > 0) ...[
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: (summary.totalSpent / summary.totalLimit)
                                .clamp(0.0, 1.0),
                            minHeight: 7,
                            backgroundColor: AppColors.onBalanceCardOverlay,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              AppColors.primaryLight,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Tổng ngân sách',
                                  style: TextStyle(
                                    color: AppColors.onBalanceCardMuted,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.xxs),
                                Text(
                                  CurrencyFormatter.formatVnd(
                                    summary.totalLimit,
                                  ),
                                  style:
                                      AppTheme.tabularStyle(
                                        Theme.of(context).textTheme.bodyLarge,
                                      ).copyWith(
                                        color: AppColors.onBalanceCard,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                const Text(
                                  'Đã chi trong ngân sách',
                                  style: TextStyle(
                                    color: AppColors.onBalanceCardMuted,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.xxs),
                                Text(
                                  CurrencyFormatter.formatVnd(
                                    summary.totalSpent,
                                  ),
                                  style:
                                      AppTheme.tabularStyle(
                                        Theme.of(context).textTheme.bodyLarge,
                                      ).copyWith(
                                        color: AppColors.onBalanceCard,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.tonalIcon(
                          key: const Key('add_budget_fab'),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.onBalanceCardOverlay,
                            foregroundColor: AppColors.onBalanceCard,
                            minimumSize: const Size(
                              140,
                              AppSpacing.minTouchTarget,
                            ),
                          ),
                          onPressed: expenseCategories.isEmpty
                              ? null
                              : () => _showBudgetDialog(
                                  context: context,
                                  expenseCategories: expenseCategories,
                                  existingBudgets: budgets,
                                  editingBudget: null,
                                  month: month,
                                  year: year,
                                ),
                          icon: const Icon(Icons.add),
                          label: Text(AppStrings.setupBudgetLabel(locale)),
                        ),
                      ),
                    ],
                  ),
                ),

                // 2. Chip / Thẻ Cảnh báo Dự báo vượt ngân sách (ẩn khi mới qua dưới 4 ngày)
                if (forecast.isVisible && summary.totalLimit > 0) ...[
                  const SizedBox(height: AppSpacing.md),
                  Builder(
                    builder: (context) {
                      final forecastColor = forecast.willExceedBudget
                          ? AppColors.warningFor(context)
                          : AppColors.incomeFor(context);
                      return Container(
                        key: const Key('budget_forecast_card'),
                        padding: AppSpacing.cardPadding,
                        decoration: BoxDecoration(
                          color: forecastColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(
                            AppSpacing.cardRadius,
                          ),
                          border: Border.all(color: forecastColor),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              forecast.willExceedBudget
                                  ? Icons.warning_amber_rounded
                                  : Icons.insights_outlined,
                              color: forecastColor,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: AppSpacing.sm,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        forecast.willExceedBudget
                                            ? 'Cảnh báo dự báo vượt ngân sách'
                                            : 'Dự báo chi tiêu cuối tháng',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: forecastColor,
                                        ),
                                      ),
                                      if (forecast.estimatedReachLimitDay !=
                                          null)
                                        Chip(
                                          visualDensity: VisualDensity.compact,
                                          backgroundColor: forecastColor
                                              .withValues(alpha: 0.16),
                                          side: BorderSide.none,
                                          label: Text(
                                            'Chạm mốc ngày ${forecast.estimatedReachLimitDay}',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: forecastColor,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: AppSpacing.xxs),
                                  Text(
                                    'Dự kiến chi cả tháng: ${CurrencyFormatter.formatVnd(forecast.projectedTotalSpend)}'
                                    '${forecast.estimatedReachLimitDay != null ? ' • Dự báo chạm hạn mức ${CurrencyFormatter.formatVnd(summary.totalLimit)} vào ngày ${forecast.estimatedReachLimitDay}' : ''}.',
                                    style: AppTheme.tabularStyle(
                                      const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],

                const SizedBox(height: AppSpacing.lg),
                SectionHeader(
                  title: 'Tiến độ theo danh mục (${progressItems.length})',
                ),
                const SizedBox(height: 12),

                if (progressItems.isEmpty)
                  EmptyState(
                    icon: Icons.pie_chart_outline,
                    message: 'Chưa có ngân sách nào cho tháng này. Hãy thiết lập ngân sách để kiểm soát chi tiêu.',
                    actionLabel: 'Thiết lập ngân sách',
                    onActionPressed: expenseCategories.isEmpty
                        ? null
                        : () => _showBudgetDialog(
                            context: context,
                            expenseCategories: expenseCategories,
                            existingBudgets: budgets,
                            editingBudget: null,
                            month: month,
                            year: year,
                          ),
                  ),

                // 3. Danh sách thanh tiến độ theo danh mục kèm nhãn chữ rõ ràng
                ...progressItems.map((item) {
                  final catName = item.category?.name ?? 'Danh mục';
                  final statusColor = _alertColor(context, item.alertLevel);

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: AppCard(
                      key: Key('budget_card_${item.budget.categoryId}'),
                      onTap: () => _showBudgetDialog(
                        context: context,
                        expenseCategories: expenseCategories,
                        existingBudgets: budgets,
                        editingBudget: item.budget,
                        month: month,
                        year: year,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  catName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: statusColor.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  _alertLabel(item),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: statusColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Semantics(
                            label:
                                'Tiến độ ngân sách $catName: đã dùng ${item.usagePercentage}%',
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: LinearProgressIndicator(
                                key: Key(
                                  'budget_progress_bar_${item.budget.categoryId}',
                                ),
                                value: item.progressBarValue,
                                minHeight: 10,
                                backgroundColor: statusColor.withValues(
                                  alpha: 0.15,
                                ),
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  statusColor,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  'Đã chi: ${CurrencyFormatter.formatVnd(item.spentAmount)} / ${CurrencyFormatter.formatVnd(item.budget.amountLimit)}',
                                  style: AppTheme.tabularStyle(
                                    const TextStyle(fontSize: 13),
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Text(
                                item.overrunAmount > 0
                                    ? 'Vượt ${CurrencyFormatter.formatVnd(item.overrunAmount)}'
                                    : 'Còn ${CurrencyFormatter.formatVnd(item.remainingAmount)}',
                                style: AppTheme.tabularStyle(
                                  TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: item.overrunAmount > 0
                                        ? AppColors.expenseFor(context)
                                        : AppColors.incomeFor(context),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
    );
  }

  Future<void> _showBudgetDialog({
    required BuildContext context,
    required List<CategoryModel> expenseCategories,
    required List<BudgetModel> existingBudgets,
    required BudgetModel? editingBudget,
    required int month,
    required int year,
  }) async {
    var selectedCategoryId =
        editingBudget?.categoryId ?? expenseCategories.first.id;
    final amountController = TextEditingController(
      text: editingBudget != null ? editingBudget.amountLimit.toString() : '',
    );
    String? errorText;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: Text(
                editingBudget == null
                    ? 'Thiết lập ngân sách tháng $month/$year'
                    : 'Chỉnh sửa ngân sách',
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: selectedCategoryId,
                      decoration: const InputDecoration(
                        labelText: 'Danh mục Chi tiêu',
                      ),
                      items: expenseCategories
                          .map(
                            (c) => DropdownMenuItem(
                              value: c.id,
                              child: Text(c.name),
                            ),
                          )
                          .toList(),
                      onChanged: editingBudget != null
                          ? null
                          : (val) {
                              if (val != null) {
                                setDialogState(() => selectedCategoryId = val);
                              }
                            },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const Key('budget_limit_input'),
                      controller: amountController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: 'Hạn mức ngân sách (₫)',
                        hintText: 'Ví dụ: 3000000',
                      ),
                    ),
                    if (errorText != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        errorText!,
                        style: TextStyle(
                          color: Theme.of(ctx).colorScheme.error,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                if (editingBudget != null)
                  TextButton(
                    key: const Key('delete_budget_button'),
                    onPressed: () async {
                      await ref
                          .read(financeRepositoryProvider)
                          .softDeleteBudget(editingBudget.id);
                      await ref
                          .read(cloudSyncProvider.notifier)
                          .triggerAutoSyncIfEnabled();
                      if (ctx.mounted) {
                        Navigator.of(ctx).pop();
                      }
                    },
                    child: Text(
                      'Xóa',
                      style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                    ),
                  ),
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Hủy'),
                ),
                FilledButton(
                  key: const Key('save_budget_button'),
                  onPressed: () async {
                    final limit =
                        int.tryParse(amountController.text.trim()) ?? 0;
                    if (limit <= 0) {
                      setDialogState(
                        () => errorText = 'Hạn mức ngân sách phải lớn hơn 0',
                      );
                      return;
                    }

                    final repo = ref.read(financeRepositoryProvider);
                    final now = DateTime.now();

                    final existingSameCat = existingBudgets
                        .where(
                          (b) =>
                              b.categoryId == selectedCategoryId &&
                              b.month == month &&
                              b.year == year,
                        )
                        .firstOrNull;

                    final target = editingBudget ?? existingSameCat;
                    final model = BudgetModel(
                      id: target?.id ?? const Uuid().v4(),
                      categoryId: selectedCategoryId,
                      amountLimit: limit,
                      month: month,
                      year: year,
                      notified80: false,
                      notified100: false,
                      createdAt: target?.createdAt ?? now,
                      updatedAt: now,
                    );

                    await repo.saveBudget(model);
                    await ref
                        .read(budgetNotificationServiceProvider)
                        .checkAndNotifyBudgets(
                          repository: repo,
                          month: month,
                          year: year,
                        );
                    await ref
                        .read(cloudSyncProvider.notifier)
                        .triggerAutoSyncIfEnabled();

                    if (ctx.mounted) {
                      Navigator.of(ctx).pop();
                    }
                  },
                  child: const Text('Lưu'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
