import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/providers/finance_providers.dart';
import '../../../core/services/budget_notification_service.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/repositories/drift_finance_repository.dart';
import '../../../domain/models/domain_models.dart';
import '../../../domain/services/finance_calculator.dart';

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

  Color _alertColor(BudgetAlertLevel level) {
    switch (level) {
      case BudgetAlertLevel.normal:
        return AppColors.primary;
      case BudgetAlertLevel.warning80:
        return AppColors.warning;
      case BudgetAlertLevel.danger100:
        return AppColors.expense;
    }
  }

  String _alertLabel(BudgetAlertLevel level) {
    switch (level) {
      case BudgetAlertLevel.normal:
        return 'Trong hạn mức';
      case BudgetAlertLevel.warning80:
        return 'Cảnh báo ≥ 80%';
      case BudgetAlertLevel.danger100:
        return 'Vượt / Chạm 100%';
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

    // Tính tổng quan ngân sách tháng từ bộ hàm thuần FinanceCalculator
    final summary = FinanceCalculator.calculateMonthlyBudgetSummary(
      budgets: budgets,
      transactions: transactions,
      month: month,
      year: year,
    );

    // Tính số ngày đã qua trong tháng để dự báo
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ngân sách'),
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
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add_budget_fab'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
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
        label: const Text('Thiết lập ngân sách'),
      ),
      body: budgetsAsync.isLoading || transactionsAsync.isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                // 1. Thẻ tổng quan Ngân sách còn lại (#0F3D31)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.balanceCardBackground,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        summary.totalRemaining >= 0
                            ? 'Ngân sách còn lại'
                            : 'Đã vượt tổng ngân sách',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        CurrencyFormatter.formatVnd(
                          summary.totalRemaining.abs(),
                        ),
                        key: const Key('budget_remaining_text'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Tổng ngân sách',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                CurrencyFormatter.formatVnd(summary.totalLimit),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Text(
                                'Đã chi trong ngân sách',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                CurrencyFormatter.formatVnd(summary.totalSpent),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // 2. Cảnh báo Dự báo vượt ngân sách (ẩn khi mới qua dưới 4 ngày)
                if (forecast.isVisible && summary.totalLimit > 0) ...[
                  const SizedBox(height: 16),
                  Container(
                    key: const Key('budget_forecast_card'),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: forecast.willExceedBudget
                          ? AppColors.warning.withValues(alpha: 0.12)
                          : AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: forecast.willExceedBudget
                            ? AppColors.warning
                            : AppColors.primary,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          forecast.willExceedBudget
                              ? Icons.warning_amber_rounded
                              : Icons.insights_outlined,
                          color: forecast.willExceedBudget
                              ? AppColors.warning
                              : AppColors.primary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                forecast.willExceedBudget
                                    ? 'Cảnh báo dự báo vượt ngân sách'
                                    : 'Dự báo chi tiêu cuối tháng',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: forecast.willExceedBudget
                                      ? AppColors.warning
                                      : AppColors.primary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Dự kiến chi cả tháng: ${CurrencyFormatter.formatVnd(forecast.projectedTotalSpend)}'
                                '${forecast.estimatedReachLimitDay != null ? ' • Dự báo chạm hạn mức ${CurrencyFormatter.formatVnd(summary.totalLimit)} vào ngày ${forecast.estimatedReachLimitDay}' : ''}.',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 24),
                Text(
                  'Tiến độ theo danh mục (${progressItems.length})',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),

                if (progressItems.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(
                        child: Text(
                          'Chưa có ngân sách nào cho tháng này. Hãy bấm "Thiết lập ngân sách".',
                        ),
                      ),
                    ),
                  ),

                // 3. Danh sách thanh tiến độ theo danh mục
                ...progressItems.map((item) {
                  final catName = item.category?.name ?? 'Danh mục';
                  final statusColor = _alertColor(item.alertLevel);

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Card(
                      key: Key('budget_card_${item.budget.categoryId}'),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => _showBudgetDialog(
                          context: context,
                          expenseCategories: expenseCategories,
                          existingBudgets: budgets,
                          editingBudget: item.budget,
                          month: month,
                          year: year,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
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
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: statusColor.withValues(
                                        alpha: 0.14,
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      '${item.usagePercentage}% • ${_alertLabel(item.alertLevel)}',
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
                              ClipRRect(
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
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Đã chi: ${CurrencyFormatter.formatVnd(item.spentAmount)} / ${CurrencyFormatter.formatVnd(item.budget.amountLimit)}',
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    item.overrunAmount > 0
                                        ? 'Vượt ${CurrencyFormatter.formatVnd(item.overrunAmount)}'
                                        : 'Còn ${CurrencyFormatter.formatVnd(item.remainingAmount)}',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: item.overrunAmount > 0
                                          ? AppColors.expense
                                          : AppColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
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
                        style: const TextStyle(color: AppColors.expense),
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
                      if (ctx.mounted) {
                        Navigator.of(ctx).pop();
                      }
                    },
                    child: const Text(
                      'Xóa',
                      style: TextStyle(color: AppColors.expense),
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

                    // Đảm bảo ràng buộc duy nhất (category_id, month, year):
                    // Nếu danh mục đã có ngân sách trong tháng/năm này thì cập nhật bản ghi đó.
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
