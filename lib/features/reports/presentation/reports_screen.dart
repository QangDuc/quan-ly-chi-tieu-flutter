import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/providers/finance_providers.dart';
import '../../../core/utils/currency_formatter.dart';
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
  DateTimeRange? _customRange;

  ({DateTime start, DateTime end}) _resolveDateRange(DateTime refDate) {
    switch (_selectedPeriod) {
      case ReportFilterPeriod.week:
        final weekday = refDate.weekday;
        final start = DateTime(
          refDate.year,
          refDate.month,
          refDate.day,
        ).subtract(Duration(days: weekday - 1));
        final end = start.add(const Duration(days: 6));
        return (start: start, end: end);
      case ReportFilterPeriod.month:
        final start = DateTime(refDate.year, refDate.month, 1);
        final end = DateTime(refDate.year, refDate.month + 1, 0);
        return (start: start, end: end);
      case ReportFilterPeriod.year:
        final start = DateTime(refDate.year, 1, 1);
        final end = DateTime(refDate.year, 12, 31);
        return (start: start, end: end);
      case ReportFilterPeriod.custom:
        if (_customRange != null) {
          return (start: _customRange!.start, end: _customRange!.end);
        }
        final start = DateTime(refDate.year, refDate.month, 1);
        final end = DateTime(refDate.year, refDate.month + 1, 0);
        return (start: start, end: end);
    }
  }

  @override
  Widget build(BuildContext context) {
    final refDate = ref.watch(currentReferenceDateProvider);
    final transactionsAsync = ref.watch(activeTransactionsStreamProvider);
    final accountsAsync = ref.watch(activeAccountsStreamProvider);
    final categoriesAsync = ref.watch(activeCategoriesStreamProvider);

    final transactions = transactionsAsync.value ?? const <TransactionModel>[];
    final accounts = accountsAsync.value ?? const <AccountModel>[];
    final categories = categoriesAsync.value ?? const <CategoryModel>[];

    final accountMap = {for (final a in accounts) a.id: a};
    final categoryMap = {for (final c in categories) c.id: c};

    final range = _resolveDateRange(refDate);
    final summary = FinanceCalculator.calculateRangeSummary(
      transactions: transactions,
      startDate: range.start,
      endDate: range.end,
    );
    final trend6Months = FinanceCalculator.calculateLast6MonthsTrend(
      transactions: transactions,
      currentMonth: refDate.month,
      currentYear: refDate.year,
    );
    final momComparison = FinanceCalculator.calculateMonthOverMonthComparison(
      transactions: transactions,
      month: refDate.month,
      year: refDate.year,
    );

    final dateFmt = DateFormat('dd/MM/yyyy');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Báo cáo'),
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
            label: const Text('CSV'),
          ),
          TextButton.icon(
            key: const Key('export_pdf_button'),
            onPressed: () async {
              try {
                await ReportExportService.exportAndSharePdf(
                  transactions: transactions,
                  accountMap: accountMap,
                  categoryMap: categoryMap,
                  startDate: range.start,
                  endDate: range.end,
                );
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Không thể xuất PDF: $e')),
                  );
                }
              }
            },
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
            label: const Text('PDF'),
          ),
        ],
      ),
      body: transactionsAsync.isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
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
                        });
                      }
                    } else {
                      setState(() => _selectedPeriod = next);
                    }
                  },
                ),
                const SizedBox(height: 8),
                Center(
                  child: Text(
                    'Kỳ báo cáo: ${dateFmt.format(range.start)} – ${dateFmt.format(range.end)}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondaryLight,
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // 2. Thẻ Tổng hợp Thu / Chi & Tỷ lệ tiết kiệm
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.balanceCardBackground,
                    borderRadius: BorderRadius.circular(20),
                  ),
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
                                    color: Colors.white70,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  CurrencyFormatter.formatVnd(
                                    summary.totalIncome,
                                  ),
                                  key: const Key('report_total_income_text'),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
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
                                    color: Colors.white70,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  CurrencyFormatter.formatVnd(
                                    summary.totalExpense,
                                  ),
                                  key: const Key('report_total_expense_text'),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const Divider(color: Colors.white24, height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Tỷ lệ tiết kiệm ((Thu − Chi) ÷ Thu)',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            summary.savingsRate.displayText,
                            key: const Key('report_savings_rate_text'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // 3. Thẻ So sánh chi tiêu với tháng trước
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: AppColors.info.withValues(
                            alpha: 0.12,
                          ),
                          foregroundColor: AppColors.info,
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
                              const SizedBox(height: 4),
                              Text(
                                momComparison.previousExpense == 0
                                    ? 'Tháng trước: 0 ₫ • Tháng này: ${CurrencyFormatter.formatVnd(momComparison.currentExpense)}'
                                    : 'Chênh lệch: ${momComparison.diffAmount >= 0 ? '+' : ''}${CurrencyFormatter.formatVnd(momComparison.diffAmount)} (${momComparison.diffPercentage}%)',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                // 4. Biểu đồ tròn Chi theo danh mục (fl_chart PieChart)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Cơ cấu chi tiêu theo danh mục',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (summary.expenseByCategory.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(24),
                            child: Center(
                              child: Text('Chưa có dữ liệu chi tiêu trong kỳ.'),
                            ),
                          )
                        else ...[
                          SizedBox(
                            height: 200,
                            child: PieChart(
                              PieChartData(
                                centerSpaceRadius: 40,
                                sectionsSpace: 2,
                                sections: summary.expenseByCategory.entries.map(
                                  (entry) {
                                    final cat = categoryMap[entry.key];
                                    final color = Color(
                                      cat?.colorValue ?? 0xFF0F7B5F,
                                    );
                                    final pct = summary.totalExpense > 0
                                        ? ((entry.value * 100) /
                                                  summary.totalExpense)
                                              .round()
                                        : 0;
                                    return PieChartSectionData(
                                      color: color,
                                      value: entry.value.toDouble(),
                                      title: '$pct%',
                                      radius: 54,
                                      titleStyle: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                      ),
                                    );
                                  },
                                ).toList(),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          ...summary.expenseByCategory.entries.map((entry) {
                            final cat = categoryMap[entry.key];
                            final color = Color(cat?.colorValue ?? 0xFF0F7B5F);
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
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
                                        const SizedBox(width: 8),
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
                                  Text(
                                    CurrencyFormatter.formatVnd(entry.value),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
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
                ),

                const SizedBox(height: 20),

                // 5. Biểu đồ cột Thu / Chi 6 tháng gần nhất (fl_chart BarChart)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Xu hướng Thu / Chi 6 tháng gần nhất',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              color: AppColors.income,
                            ),
                            const SizedBox(width: 6),
                            const Text(
                              'Thu nhập',
                              style: TextStyle(fontSize: 12),
                            ),
                            const SizedBox(width: 16),
                            Container(
                              width: 12,
                              height: 12,
                              color: AppColors.expense,
                            ),
                            const SizedBox(width: 6),
                            const Text(
                              'Chi tiêu',
                              style: TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          height: 210,
                          child: BarChart(
                            BarChartData(
                              gridData: const FlGridData(show: false),
                              borderData: FlBorderData(show: false),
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
                                      color: AppColors.income,
                                      width: 10,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    BarChartRodData(
                                      toY: item.expense.toDouble(),
                                      color: AppColors.expense,
                                      width: 10,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ],
                                );
                              }),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
