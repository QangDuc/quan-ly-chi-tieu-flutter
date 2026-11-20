import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/providers/finance_providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/state_widgets.dart';
import '../../../domain/models/domain_models.dart';
import '../../../domain/services/finance_calculator.dart';
import '../../transactions/presentation/recurring_rules_screen.dart';

class OverviewScreen extends ConsumerStatefulWidget {
  const OverviewScreen({super.key});

  @override
  ConsumerState<OverviewScreen> createState() => _OverviewScreenState();
}

class _OverviewScreenState extends ConsumerState<OverviewScreen> {
  int _touchedPieIndex = -1;

  static const List<IconData> _categoryIcons = [
    Icons.restaurant,
    Icons.directions_car,
    Icons.movie,
    Icons.receipt_long,
    Icons.shopping_bag,
    Icons.medical_services,
    Icons.school,
    Icons.payments,
    Icons.card_giftcard,
    Icons.trending_up,
    Icons.attach_money,
  ];

  IconData _categoryIcon(int? code, IconData fallback) {
    if (code == null) return fallback;
    for (final icon in _categoryIcons) {
      if (icon.codePoint == code) return icon;
    }
    return fallback;
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(appLocaleProvider);
    final refDate = ref.watch(currentReferenceDateProvider);
    final accountsState = ref.watch(accountsWithBalanceProvider);
    final transactionsAsync = ref.watch(activeTransactionsStreamProvider);
    final categoriesAsync = ref.watch(activeCategoriesStreamProvider);

    if (accountsState.isLoading && transactionsAsync.isLoading) {
      return Scaffold(
        appBar: AppBar(title: Text(AppStrings.navOverview(locale))),
        body: const LoadingPlaceholder(),
      );
    }

    if (transactionsAsync.hasError) {
      return Scaffold(
        appBar: AppBar(title: Text(AppStrings.navOverview(locale))),
        body: ErrorState(
          message: 'Không thể tải dữ liệu tổng quan.',
          onRetry: () => ref.invalidate(activeTransactionsStreamProvider),
        ),
      );
    }

    final transactions = transactionsAsync.value ?? const <TransactionModel>[];
    final categories = categoriesAsync.value ?? const <CategoryModel>[];
    final categoryMap = {for (final c in categories) c.id: c};

    final totalBalance = accountsState.value?.totalBalance ?? 0;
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
    final pieEntries = expenseByCategory.entries.toList();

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
        key: const PageStorageKey<String>('overview_scroll'),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          96,
        ),
        children: [
          // 1. Thẻ số dư Hero Emerald Gradient + Thu/Chi tháng
          HeroBalanceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        AppStrings.totalBalance(locale),
                        style: const TextStyle(
                          color: AppColors.onBalanceCardMuted,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.onBalanceCardOverlay,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${refDate.month.toString().padLeft(2, '0')}/${refDate.year}',
                        style: AppTheme.tabularStyle(
                          const TextStyle(
                            color: AppColors.onBalanceCard,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  CurrencyFormatter.formatVnd(totalBalance),
                  key: const Key('overview_total_balance_text'),
                  style: AppTheme.tabularStyle(
                    Theme.of(context).textTheme.headlineMedium,
                  ).copyWith(color: AppColors.onBalanceCard),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.onBalanceCardOverlay,
                          borderRadius: BorderRadius.circular(
                            AppSpacing.inputRadius,
                          ),
                          border: Border.all(
                            color: AppColors.onBalanceCardDivider,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.south_west_rounded,
                                  size: 14,
                                  color: AppColors.primaryLight,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    AppStrings.monthlyIncome(locale),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.onBalanceCardMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xxs),
                            Text(
                              CurrencyFormatter.formatVnd(monthlyIncome),
                              key: const Key('overview_monthly_income_text'),
                              style:
                                  AppTheme.tabularStyle(
                                    Theme.of(context).textTheme.bodyLarge,
                                  ).copyWith(
                                    color: AppColors.onBalanceCard,
                                    fontWeight: FontWeight.w700,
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
                          color: AppColors.onBalanceCardOverlay,
                          borderRadius: BorderRadius.circular(
                            AppSpacing.inputRadius,
                          ),
                          border: Border.all(
                            color: AppColors.onBalanceCardDivider,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.north_east_rounded,
                                  size: 14,
                                  color: AppColors.expenseDark,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    AppStrings.monthlyExpense(locale),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.onBalanceCardMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xxs),
                            Text(
                              CurrencyFormatter.formatVnd(monthlyExpense),
                              key: const Key('overview_monthly_expense_text'),
                              style:
                                  AppTheme.tabularStyle(
                                    Theme.of(context).textTheme.bodyLarge,
                                  ).copyWith(
                                    color: AppColors.onBalanceCard,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.onBalanceCardOverlay,
                    foregroundColor: AppColors.onBalanceCard,
                    minimumSize: const Size(140, AppSpacing.minTouchTarget),
                  ),
                  onPressed: () => context.push('/accounts'),
                  icon: const Icon(Icons.account_balance_wallet_outlined),
                  label: Text(AppStrings.accountsAndWallets(locale)),
                ),
              ],
            ),
          ),

          const SizedBox(height: AppSpacing.lg),

          // 2. Chip các ví cuộn ngang
          SectionHeader(
            title: AppStrings.walletChipsTitle(locale),
            actionLabel: AppStrings.isEnglish(locale) ? 'Manage' : 'Quản lý',
            onActionPressed: () => context.push('/accounts'),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (walletItems.isEmpty)
            EmptyState(
              icon: Icons.account_balance_wallet_outlined,
              message: 'Chưa có ví nào. Hãy thêm ví để bắt đầu theo dõi.',
              actionLabel: 'Thêm ví',
              onActionPressed: () => context.push('/accounts'),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: walletItems.map((item) {
                  final color = Color(item.account.colorValue);
                  return Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.sm),
                    child: ActionChip(
                      avatar: CircleAvatar(backgroundColor: color, radius: 10),
                      label: Text(
                        '${item.account.name}: ${CurrencyFormatter.formatVnd(item.balance)}',
                        style: AppTheme.tabularStyle(
                          Theme.of(context).textTheme.bodyMedium,
                        ).copyWith(fontWeight: FontWeight.w600),
                      ),
                      onPressed: () => context.push('/accounts'),
                    ),
                  );
                }).toList(),
              ),
            ),

          const SizedBox(height: AppSpacing.lg),

          // 3. Biểu đồ tròn chi theo danh mục (chạm vào lát hiện số tiền & %)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.expensePieTitle(locale),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                if (pieEntries.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(AppSpacing.md),
                    child: Center(
                      child: Text('Chưa có giao dịch chi tiêu trong tháng.'),
                    ),
                  )
                else ...[
                  if (_touchedPieIndex >= 0 &&
                      _touchedPieIndex < pieEntries.length) ...[
                    Builder(
                      builder: (context) {
                        final touched = pieEntries[_touchedPieIndex];
                        final cat = categoryMap[touched.key];
                        final pct = monthlyExpense > 0
                            ? ((touched.value * 100) / monthlyExpense).round()
                            : 0;
                        return Container(
                          margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: AppSpacing.sm,
                          ),
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(
                              AppSpacing.inputRadius,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                                type: TransactionType.expense,
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                  Semantics(
                    label:
                        'Biểu đồ tròn cơ cấu chi tiêu tháng theo danh mục, tổng chi ${CurrencyFormatter.formatVnd(monthlyExpense)}',
                    child: SizedBox(
                      height: 184,
                      child: PieChart(
                        PieChartData(
                          centerSpaceRadius: 36,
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
                            final e = pieEntries[i];
                            final cat = categoryMap[e.key];
                            final color = Color(
                              cat?.colorValue ?? AppColors.primary.toARGB32(),
                            );
                            final isTouched = i == _touchedPieIndex;
                            final pct = monthlyExpense > 0
                                ? ((e.value * 100) / monthlyExpense).round()
                                : 0;
                            return PieChartSectionData(
                              color: color,
                              value: e.value.toDouble(),
                              title: isTouched
                                  ? '$pct%\n${CurrencyFormatter.formatNumber(e.value)}'
                                  : '$pct%',
                              radius: isTouched ? 58 : 48,
                              titleStyle: const TextStyle(
                                color: AppColors.onPrimary,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            );
                          }),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...pieEntries.map((e) {
                    final cat = categoryMap[e.key];
                    final color = Color(
                      cat?.colorValue ?? AppColors.primary.toARGB32(),
                    );
                    final ratio = monthlyExpense > 0
                        ? (e.value / monthlyExpense).clamp(0.0, 1.0)
                        : 0.0;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Row(
                                  children: [
                                    Container(
                                      width: 10,
                                      height: 10,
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
                              MoneyText(amount: e.value, showSign: false),
                            ],
                          ),
                          const SizedBox(height: 4),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: ratio,
                              minHeight: 5,
                              backgroundColor: color.withValues(alpha: 0.14),
                              valueColor: AlwaysStoppedAnimation<Color>(color),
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

          const SizedBox(height: AppSpacing.lg),

          // 4. Giao dịch gần đây có nút "Xem tất cả"
          SectionHeader(
            title: AppStrings.recentTransactionsTitle(locale),
            actionLabel: AppStrings.isEnglish(locale)
                ? 'View all'
                : 'Xem tất cả',
            onActionPressed: () => context.go('/transactions'),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (recentTransactions.isEmpty)
            EmptyState(
              icon: Icons.receipt_long_outlined,
              message: 'Chưa có giao dịch nào. Hãy ghi chép khoản đầu tiên!',
              actionLabel: 'Thêm giao dịch',
              onActionPressed: () => context.push('/transactions/add'),
            )
          else
            ...recentTransactions.map((tx) {
              final cat = categoryMap[tx.categoryId];
              final isExp = tx.type == TransactionType.expense;
              final isInc = tx.type == TransactionType.income;
              final fallbackColor = isExp
                  ? AppColors.expenseFor(context)
                  : (isInc
                        ? AppColors.incomeFor(context)
                        : AppColors.infoFor(context));
              final avatarColor = cat != null
                  ? Color(cat.colorValue)
                  : fallbackColor;
              final fallbackIcon = isExp
                  ? Icons.arrow_upward
                  : (isInc ? Icons.arrow_downward : Icons.swap_horiz);
              final leadingIcon = _categoryIcon(cat?.iconCode, fallbackIcon);

              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: AppCard(
                  padding: EdgeInsets.zero,
                  child: ListTile(
                    onTap: () => context.push('/transactions/add', extra: tx),
                    leading: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: avatarColor.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(leadingIcon, color: avatarColor, size: 22),
                    ),
                    title: Text(
                      cat?.name ?? tx.type.label,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${dateFmt.format(tx.transactionDate)}${tx.note != null ? ' • ${tx.note}' : ''}',
                    ),
                    trailing: MoneyText(amount: tx.amount, type: tx.type),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
