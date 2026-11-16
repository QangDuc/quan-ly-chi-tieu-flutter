import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/providers/finance_providers.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../domain/models/domain_models.dart';
import '../../../domain/services/finance_calculator.dart';
import '../../transactions/presentation/recurring_rules_screen.dart';

class OverviewScreen extends ConsumerWidget {
  const OverviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(appLocaleProvider);
    final refDate = ref.watch(currentReferenceDateProvider);
    final accountsState = ref.watch(accountsWithBalanceProvider);
    final transactionsAsync = ref.watch(activeTransactionsStreamProvider);
    final categoriesAsync = ref.watch(activeCategoriesStreamProvider);

    final transactions = transactionsAsync.value ?? const <TransactionModel>[];
    final categories = categoriesAsync.value ?? const <CategoryModel>[];
    final categoryMap = {for (final c in categories) c.id: c};

    final totalBalance = accountsState.value?.totalBalance ?? 24850000;
    final walletItems =
        accountsState.value?.items ??
        const <({AccountModel account, int balance})>[];

    final monthlyIncome = FinanceCalculator.calculateMonthlyIncome(
      transactions: transactions,
      month: refDate.month,
      year: refDate.year,
    );
    final monthlyExpense = FinanceCalculator.calculateMonthlyExpense(
      transactions: transactions,
      month: refDate.month,
      year: refDate.year,
    );
    final expenseByCategory = FinanceCalculator.calculateExpenseByCategory(
      transactions: transactions,
      month: refDate.month,
      year: refDate.year,
    );

    final recentTransactions = transactions.take(5).toList();
    final dateFmt = DateFormat('dd/MM/yyyy');

    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.navOverview(locale)),
        actions: [
          IconButton(
            tooltip: 'Giao dịch định kỳ',
            icon: const Icon(Icons.repeat),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const RecurringRulesScreen()),
              );
            },
          ),
          IconButton(
            tooltip: 'Danh mục',
            icon: const Icon(Icons.category_outlined),
            onPressed: () => context.push('/categories'),
          ),
          IconButton(
            key: const Key('open_settings_button'),
            tooltip: 'Cài đặt',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 1. Thẻ số dư nền #0F3D31 + Thu/Chi tháng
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
                  AppStrings.totalBalance(locale),
                  style: const TextStyle(color: Colors.white70, fontSize: 14),
                ),
                const SizedBox(height: 8),
                Text(
                  CurrencyFormatter.formatVnd(totalBalance),
                  key: const Key('overview_total_balance_text'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppStrings.monthlyIncome(locale),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              CurrencyFormatter.formatVnd(monthlyIncome),
                              key: const Key('overview_monthly_income_text'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppStrings.monthlyExpense(locale),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              CurrencyFormatter.formatVnd(monthlyExpense),
                              key: const Key('overview_monthly_expense_text'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white.withValues(alpha: 0.15),
                    foregroundColor: Colors.white,
                    minimumSize: const Size(140, 48),
                  ),
                  onPressed: () => context.push('/accounts'),
                  icon: const Icon(Icons.account_balance_wallet_outlined),
                  label: Text(AppStrings.accountsAndWallets(locale)),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // 2. Chip các ví
          Text(
            AppStrings.walletChipsTitle(locale),
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: walletItems.map((item) {
              final color = Color(item.account.colorValue);
              return ActionChip(
                avatar: CircleAvatar(backgroundColor: color, radius: 10),
                label: Text(
                  '${item.account.name}: ${CurrencyFormatter.formatVnd(item.balance)}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                onPressed: () => context.push('/accounts'),
              );
            }).toList(),
          ),

          const SizedBox(height: 20),

          // 3. Biểu đồ tròn chi theo danh mục
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppStrings.expensePieTitle(locale),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (expenseByCategory.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(
                        child: Text('Chưa có giao dịch chi tiêu trong tháng.'),
                      ),
                    )
                  else ...[
                    SizedBox(
                      height: 180,
                      child: PieChart(
                        PieChartData(
                          centerSpaceRadius: 36,
                          sectionsSpace: 2,
                          sections: expenseByCategory.entries.map((e) {
                            final cat = categoryMap[e.key];
                            final color = Color(cat?.colorValue ?? 0xFF0F7B5F);
                            final pct = monthlyExpense > 0
                                ? ((e.value * 100) / monthlyExpense).round()
                                : 0;
                            return PieChartSectionData(
                              color: color,
                              value: e.value.toDouble(),
                              title: '$pct%',
                              radius: 48,
                              titleStyle: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ...expenseByCategory.entries.map((e) {
                      final cat = categoryMap[e.key];
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                cat?.name ?? 'Danh mục',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Text(
                              CurrencyFormatter.formatVnd(e.value),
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

          // 4. Giao dịch gần đây
          Text(
            AppStrings.recentTransactionsTitle(locale),
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          if (recentTransactions.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: Text('Chưa có giao dịch nào.')),
              ),
            )
          else
            ...recentTransactions.map((tx) {
              final cat = categoryMap[tx.categoryId];
              final isExp = tx.type == TransactionType.expense;
              final isInc = tx.type == TransactionType.income;
              final color = isExp
                  ? AppColors.expense
                  : (isInc ? AppColors.income : AppColors.info);
              final prefix = isExp ? '-' : (isInc ? '+' : '');

              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: color.withValues(alpha: 0.15),
                      foregroundColor: color,
                      child: Icon(
                        isExp
                            ? Icons.arrow_upward
                            : (isInc ? Icons.arrow_downward : Icons.swap_horiz),
                      ),
                    ),
                    title: Text(
                      cat?.name ?? tx.type.label,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${dateFmt.format(tx.transactionDate)}${tx.note != null ? ' • ${tx.note}' : ''}',
                    ),
                    trailing: Text(
                      '$prefix${CurrencyFormatter.formatVnd(tx.amount)}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: color,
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
}
