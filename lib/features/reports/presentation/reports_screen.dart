import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/providers/finance_providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/state_widgets.dart';
import '../../../domain/models/domain_models.dart';
import '../../../domain/services/finance_calculator.dart';
import '../services/report_export_service.dart';

enum ReportFilterPeriod {
  week('Tuần'),
  month('Tháng'),
  year('Năm'),
  custom('Tùy chọn');

  final String label;
  const ReportFilterPeriod(this.label);
}

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  ReportFilterPeriod _selectedPeriod = ReportFilterPeriod.month;
  CategoryType _pieChartType = CategoryType.expense;
  DateTimeRange? _customRange;
  int _periodOffset = 0;
  int _touchedPieIndex = -1;

  DateTime _shiftedReference(DateTime base) {
    switch (_selectedPeriod) {
      case ReportFilterPeriod.week:
        return base.add(Duration(days: 7 * _periodOffset));
      case ReportFilterPeriod.month:
        return DateTime(base.year, base.month + _periodOffset, base.day);
      case ReportFilterPeriod.year:
        return DateTime(base.year + _periodOffset, base.month, base.day);
      case ReportFilterPeriod.custom:
        return base;
    }
  }

  ({DateTime start, DateTime end}) _resolveDateRange(DateTime refDate) {
    final anchor = _shiftedReference(refDate);
    switch (_selectedPeriod) {
      case ReportFilterPeriod.week:
        final weekday = anchor.weekday;
        final start = DateTime(
          anchor.year,
          anchor.month,
          anchor.day,
        ).subtract(Duration(days: weekday - 1));
        final end = start.add(const Duration(days: 6));
        return (start: start, end: end);
      case ReportFilterPeriod.month:
        final start = DateTime(anchor.year, anchor.month, 1);
        final end = DateTime(anchor.year, anchor.month + 1, 0);
        return (start: start, end: end);
      case ReportFilterPeriod.year:
        final start = DateTime(anchor.year, 1, 1);
        final end = DateTime(anchor.year, 12, 31);
        return (start: start, end: end);
      case ReportFilterPeriod.custom:
        if (_customRange != null) {
          return (start: _customRange!.start, end: _customRange!.end);
        }
        final start = DateTime(anchor.year, anchor.month, 1);
        final end = DateTime(anchor.year, anchor.month + 1, 0);
        return (start: start, end: end);
    }
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(appLocaleProvider);
    final refDate = ref.watch(currentReferenceDateProvider);
    final transactionsAsync = ref.watch(activeTransactionsStreamProvider);
    final accountsAsync = ref.watch(activeAccountsStreamProvider);
    final categoriesAsync = ref.watch(activeCategoriesStreamProvider);

    final transactions = transactionsAsync.value ?? const <TransactionModel>[];
    final accounts = accountsAsync.value ?? const <AccountModel>[];
    final categories = categoriesAsync.value ?? const <CategoryModel>[];

    final accountMap = {for (final a in accounts) a.id: a};
    final categoryMap = {for (final c in categories) c.id: c};

    final anchor = _shiftedReference(refDate);
    final range = _resolveDateRange(refDate);
    final rangeTransactions = FinanceCalculator.filterTransactionsByRange(
      transactions: transactions,
      startDate: range.start,
      endDate: range.end,
    );
    final summary = FinanceCalculator.calculateRangeSummary(
      transactions: transactions,
      startDate: range.start,
      endDate: range.end,
    );
    final incomeByCategory = <String, int>{};
    final topExpenses =
        rangeTransactions
            .where((t) => t.type == TransactionType.expense)
            .toList()
          ..sort((a, b) => b.amount.compareTo(a.amount));
    for (final tx in rangeTransactions) {
      if (tx.type == TransactionType.income && tx.categoryId != null) {
        incomeByCategory[tx.categoryId!] =
            (incomeByCategory[tx.categoryId!] ?? 0) + tx.amount;
      }
    }
    final top5Expenses = topExpenses.take(5).toList();

    final trend6Months = FinanceCalculator.calculateLast6MonthsTrend(
      transactions: transactions,
      currentMonth: anchor.month,
      currentYear: anchor.year,
    );
    final momComparison = FinanceCalculator.calculateMonthOverMonthComparison(
      transactions: transactions,
      month: anchor.month,
      year: anchor.year,
    );

    final dateFmt = DateFormat('dd/MM/yyyy');
    final isExpensePie = _pieChartType == CategoryType.expense;
    final pieMap = isExpensePie ? summary.expenseByCategory : incomeByCategory;
    final pieTotal = isExpensePie ? summary.totalExpense : summary.totalIncome;
    final pieEntries = pieMap.entries.toList();
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.reportsTitle(locale)),
        actions: [
          TextButton.icon(
            key: const Key('export_csv_button'),
            onPressed: () async {
              try {
                await ReportExportService.exportAndShareCsv(
                  transactions: transactions,
                  accountMap: accountMap,
                  categoryMap: categoryMap,
                  startDate: range.start,
                  endDate: range.end,
                );
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Không thể xuất CSV: $e')),
                  );
                }
              }
            },
            icon: const Icon(Icons.table_view_outlined, size: 18),
            label: Text(AppStrings.exportCsvLabel(locale)),
          ),
        ],
      ),
      body: transactionsAsync.hasError
          ? ErrorState(
              message: 'Không thể tải dữ liệu báo cáo.',
              onRetry: () => ref.invalidate(activeTransactionsStreamProvider),
            )
          : transactionsAsync.isLoading
          ? const LoadingPlaceholder()
          : ListView(
              key: const PageStorageKey<String>('reports_scroll'),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                96,
              ),
              children: [
                // 1. Bộ lọc thời gian: Tuần / Tháng / Năm / Tùy chọn
                SegmentedButton<ReportFilterPeriod>(
                  segments: ReportFilterPeriod.values
                      .map(
                        (p) => ButtonSegment<ReportFilterPeriod>(
                          value: p,
                          label: Text(p.label),
                        ),
                      )
                      .toList(),
                  selected: {_selectedPeriod},
                  onSelectionChanged: (selection) async {
                    final next = selection.first;
                    if (next == ReportFilterPeriod.custom) {
                      final picked = await showDateRangePicker(
                        context: context,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                        initialDateRange:
                            _customRange ??
                            DateTimeRange(start: range.start, end: range.end),
                      );
                      if (picked != null) {
                        setState(() {
                          _selectedPeriod = next;
                          _customRange = picked;
                          _periodOffset = 0;
                        });
                      }
                    } else {
                      setState(() {
                        _selectedPeriod = next;
                        _periodOffset = 0;
                      });
                    }
                  },
                ),
                const SizedBox(height: AppSpacing.sm),

                // Mũi tên chuyển kỳ báo cáo
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      key: const Key('report_prev_period_button'),
                      tooltip: 'Kỳ trước',
                      onPressed: _selectedPeriod == ReportFilterPeriod.custom
                          ? null
                          : () => setState(() => _periodOffset -= 1),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Flexible(
                      child: Text(
                        'Kỳ báo cáo: ${dateFmt.format(range.start)} – ${dateFmt.format(range.end)}',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    IconButton(
                      key: const Key('report_next_period_button'),
                      tooltip: 'Kỳ sau',
                      onPressed: _selectedPeriod == ReportFilterPeriod.custom
                          ? null
                          : () => setState(() => _periodOffset += 1),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // 2. Thẻ Tổng hợp Thu / Chi & Tỷ lệ tiết kiệm
                HeroBalanceCard(
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Tổng thu',
                                  style: TextStyle(
                                    color: AppColors.onBalanceCardMuted,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.xxs),
                                Text(
                                  CurrencyFormatter.formatVnd(
                                    summary.totalIncome,
                                  ),
                                  key: const Key('report_total_income_text'),
                                  style:
                                      AppTheme.tabularStyle(
                                        theme.textTheme.titleMedium,
                                      ).copyWith(
                                        color: AppColors.onBalanceCard,
                                        fontSize: 18,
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
                                  'Tổng chi',
                                  style: TextStyle(
                                    color: AppColors.onBalanceCardMuted,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.xxs),
                                Text(
                                  CurrencyFormatter.formatVnd(
                                    summary.totalExpense,
                                  ),
                                  key: const Key('report_total_expense_text'),
                                  style:
                                      AppTheme.tabularStyle(
                                        theme.textTheme.titleMedium,
                                      ).copyWith(
                                        color: AppColors.onBalanceCard,
                                        fontSize: 18,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const Divider(
                        color: AppColors.onBalanceCardDivider,
                        height: 24,
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Expanded(
                            child: Text(
                              'Tỷ lệ tiết kiệm ((Thu − Chi) ÷ Thu)',
                              style: TextStyle(
                                color: AppColors.onBalanceCardMuted,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          Text(
                            summary.savingsRate.displayText,
                            key: const Key('report_savings_rate_text'),
                            style:
                                AppTheme.tabularStyle(
                                  theme.textTheme.titleLarge,
                                ).copyWith(
                                  color: AppColors.onBalanceCard,
                                  fontSize: 22,
                                ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppSpacing.md),

                // 3. Thẻ So sánh chi tiêu với tháng trước
                AppCard(
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: AppColors.infoFor(context)
                            .withValues(alpha: 0.14),
                        foregroundColor: AppColors.infoFor(context),
                        child: const Icon(Icons.compare_arrows),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'So sánh chi tiêu với tháng trước',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: AppSpacing.xxs),
                            Text(
                              momComparison.previousExpense == 0
                                  ? 'Tháng trước: 0 ₫ • Tháng này: ${CurrencyFormatter.formatVnd(momComparison.currentExpense)}'
                                  : 'Chênh lệch: ${momComparison.diffAmount >= 0 ? '+' : ''}${CurrencyFormatter.formatVnd(momComparison.diffAmount)} (${momComparison.diffPercentage}%)',
                              style: AppTheme.tabularStyle(
                                const TextStyle(fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // 4. Biểu đồ tròn Chi / Thu theo danh mục (chạm vào lát hiện tooltip)
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isExpensePie
                            ? AppStrings.expenseBreakdownTitle(locale)
                            : AppStrings.incomeBreakdownTitle(locale),
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      SegmentedButton<CategoryType>(
                        key: const Key('report_pie_type_segmented'),
                        showSelectedIcon: false,
                        style: const ButtonStyle(
                          visualDensity: VisualDensity.compact,
                        ),
                        segments: const [
                          ButtonSegment(
                            value: CategoryType.expense,
                            label: Text('Chi tiêu'),
                          ),
                          ButtonSegment(
                            value: CategoryType.income,
                            label: Text('Thu nhập'),
                          ),
                        ],
                        selected: {_pieChartType},
                        onSelectionChanged: (sel) {
                          setState(() {
                            _pieChartType = sel.first;
                            _touchedPieIndex = -1;
                          });
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (pieEntries.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: Center(
                            child: Text(
                              isExpensePie
                                  ? 'Chưa có dữ liệu chi tiêu trong kỳ.'
                                  : 'Chưa có dữ liệu thu nhập trong kỳ.',
                            ),
                          ),
                        )
                      else ...[
                        if (_touchedPieIndex >= 0 &&
                            _touchedPieIndex < pieEntries.length) ...[
                          Builder(
                            builder: (context) {
                              final touched = pieEntries[_touchedPieIndex];
                              final cat = categoryMap[touched.key];
                              final pct = pieTotal > 0
                                  ? ((touched.value * 100) / pieTotal).round()
                                  : 0;
                              return Container(
                                margin: const EdgeInsets.only(
                                  bottom: AppSpacing.sm,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: AppSpacing.sm,
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      theme.colorScheme.surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(
                                    AppSpacing.inputRadius,
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${cat?.name ?? 'Danh mục'} ($pct%)',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    MoneyText(
                                      amount: touched.value,
                                      type: isExpensePie
                                          ? TransactionType.expense
                                          : TransactionType.income,
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ],
                        Semantics(
                          label:
                              'Biểu đồ tròn cơ cấu ${isExpensePie ? 'chi tiêu' : 'thu nhập'} theo danh mục, tổng ${CurrencyFormatter.formatVnd(pieTotal)}',
                          child: SizedBox(
                            height: 200,
                            child: PieChart(
                              PieChartData(
                                centerSpaceRadius: 40,
                                sectionsSpace: 2,
                                pieTouchData: PieTouchData(
                                  touchCallback: (event, response) {
                                    setState(() {
                                      if (!event.isInterestedForInteractions ||
                                          response == null ||
                                          response.touchedSection == null) {
                                        _touchedPieIndex = -1;
                                        return;
                                      }
                                      _touchedPieIndex = response
                                          .touchedSection!
                                          .touchedSectionIndex;
                                    });
                                  },
                                ),
                                sections: List.generate(pieEntries.length, (i) {
                                  final entry = pieEntries[i];
                                  final cat = categoryMap[entry.key];
                                  final color = Color(
                                    cat?.colorValue ??
                                        AppColors.primary.toARGB32(),
                                  );
                                  final isTouched = i == _touchedPieIndex;
                                  final pct = pieTotal > 0
                                      ? ((entry.value * 100) / pieTotal).round()
                                      : 0;
                                  return PieChartSectionData(
                                    color: color,
                                    value: entry.value.toDouble(),
                                    title: isTouched
                                        ? '$pct%\n${CurrencyFormatter.formatNumber(entry.value)}'
                                        : '$pct%',
                                    radius: isTouched ? 62 : 54,
                                    titleStyle: const TextStyle(
                                      color: AppColors.onPrimary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  );
                                }),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        ...pieEntries.map((entry) {
                          final cat = categoryMap[entry.key];
                          final color = Color(
                            cat?.colorValue ?? AppColors.primary.toARGB32(),
                          );
                          final ratio = pieTotal > 0
                              ? (entry.value / pieTotal).clamp(0.0, 1.0)
                              : 0.0;
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 12,
                                            height: 12,
                                            decoration: BoxDecoration(
                                              color: color,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: AppSpacing.sm),
                                          Expanded(
                                            child: Text(
                                              cat?.name ?? 'Danh mục',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    MoneyText(
                                      amount: entry.value,
                                      showSign: false,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: ratio,
                                    minHeight: 5,
                                    backgroundColor: color.withValues(
                                      alpha: 0.14,
                                    ),
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      color,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // 5. Biểu đồ cột Thu / Chi 6 tháng gần nhất (có tooltip khi chạm cột + Semantics)
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Xu hướng Thu / Chi 6 tháng gần nhất',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.md,
                        runSpacing: AppSpacing.xxs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 12,
                                height: 12,
                                color: AppColors.incomeFor(context),
                              ),
                              const SizedBox(width: 6),
                              const Text(
                                'Thu nhập',
                                style: TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 12,
                                height: 12,
                                color: AppColors.expenseFor(context),
                              ),
                              const SizedBox(width: 6),
                              const Text(
                                'Chi tiêu',
                                style: TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Semantics(
                        label: 'Biểu đồ cột xu hướng thu và chi trong 6 tháng gần nhất',
                        child: SizedBox(
                          height: 210,
                          child: BarChart(
                            BarChartData(
                              gridData: const FlGridData(show: false),
                              borderData: FlBorderData(show: false),
                              barTouchData: BarTouchData(
                                enabled: true,
                                touchTooltipData: BarTouchTooltipData(
                                  getTooltipItem:
                                      (group, groupIndex, rod, rodIndex) {
                                        final item = trend6Months[groupIndex];
                                        final label = rodIndex == 0
                                            ? 'Thu T${item.month}'
                                            : 'Chi T${item.month}';
                                        return BarTooltipItem(
                                          '$label\n${CurrencyFormatter.formatVnd(rod.toY.round())}',
                                          const TextStyle(
                                            color: AppColors.onPrimary,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 12,
                                          ),
                                        );
                                      },
                                ),
                              ),
                              titlesData: FlTitlesData(
                                leftTitles: const AxisTitles(
                                  sideTitles: SideTitles(showTitles: false),
                                ),
                                rightTitles: const AxisTitles(
                                  sideTitles: SideTitles(showTitles: false),
                                ),
                                topTitles: const AxisTitles(
                                  sideTitles: SideTitles(showTitles: false),
                                ),
                                bottomTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    getTitlesWidget: (value, meta) {
                                      final idx = value.toInt();
                                      if (idx < 0 ||
                                          idx >= trend6Months.length) {
                                        return const SizedBox.shrink();
                                      }
                                      final item = trend6Months[idx];
                                      return Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: Text(
                                          'T${item.month}',
                                          style: const TextStyle(fontSize: 11),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                              barGroups: List.generate(trend6Months.length, (
                                index,
                              ) {
                                final item = trend6Months[index];
                                return BarChartGroupData(
                                  x: index,
                                  barRods: [
                                    BarChartRodData(
                                      toY: item.income.toDouble(),
                                      color: AppColors.incomeFor(context),
                                      width: 10,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    BarChartRodData(
                                      toY: item.expense.toDouble(),
                                      color: AppColors.expenseFor(context),
                                      width: 10,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ],
                                );
                              }),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // 6. Top khoản chi lớn nhất trong kỳ
                AppCard(
                  key: const Key('report_top_expenses_card'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.topExpensesTitle(locale),
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (top5Expenses.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(
                            vertical: AppSpacing.md,
                          ),
                          child: Text('Chưa có khoản chi nào trong kỳ.'),
                        )
                      else
                        ...top5Expenses.asMap().entries.map((entry) {
                          final idx = entry.key + 1;
                          final tx = entry.value;
                          final cat = categoryMap[tx.categoryId];
                          return Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.xxs,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '$idx. ${cat?.name ?? 'Chi tiêu'}${tx.note != null && tx.note!.isNotEmpty ? ' • ${tx.note}' : ''}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        dateFmt.format(tx.transactionDate),
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                MoneyText(
                                  amount: tx.amount,
                                  type: TransactionType.expense,
                                ),
                              ],
                            ),
                          );
                        }),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
