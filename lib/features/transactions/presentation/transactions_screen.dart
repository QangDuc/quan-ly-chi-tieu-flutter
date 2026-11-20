import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/providers/finance_providers.dart';
import '../../../core/services/budget_notification_service.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/state_widgets.dart';
import '../../../data/repositories/drift_finance_repository.dart';
import '../../../domain/models/domain_models.dart';
import '../../cloud_sync/services/supabase_sync_service.dart';
import 'recurring_rules_screen.dart';
import 'transaction_form_screen.dart';

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  String _searchQuery = '';
  TransactionType? _filterType;
  String? _filterAccountId;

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
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String val) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) {
        setState(() => _searchQuery = val.trim().toLowerCase());
      }
    });
  }

  DateTime _dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(appLocaleProvider);
    final transactionsAsync = ref.watch(activeTransactionsStreamProvider);
    final accountsAsync = ref.watch(activeAccountsStreamProvider);
    final categoriesAsync = ref.watch(activeCategoriesStreamProvider);

    final accounts = accountsAsync.value ?? const <AccountModel>[];
    final categories = categoriesAsync.value ?? const <CategoryModel>[];

    final accountMap = {for (final a in accounts) a.id: a};
    final categoryMap = {for (final c in categories) c.id: c};
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.transactionsTitle(locale)),
        actions: [
          IconButton(
            key: const Key('open_recurring_rules_button'),
            tooltip: 'Giao dịch định kỳ',
            icon: const Icon(Icons.repeat),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const RecurringRulesScreen()),
              );
            },
          ),
          IconButton(
            key: const Key('add_tx_appbar_button'),
            tooltip: 'Thêm giao dịch',
            icon: const Icon(Icons.add),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const TransactionFormScreen(),
                ),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Thanh tìm kiếm (debounce) và Bộ lọc
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.sm,
            ),
            child: Column(
              children: [
                TextField(
                  key: const Key('transaction_search_input'),
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: AppStrings.searchTransactionsHint(locale),
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            tooltip: 'Xóa từ khóa tìm kiếm',
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchDebounce?.cancel();
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    isDense: true,
                  ),
                  onChanged: _onSearchChanged,
                ),
                const SizedBox(height: AppSpacing.sm),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        label: const Text('Tất cả'),
                        selected: _filterType == null,
                        onSelected: (_) => setState(() => _filterType = null),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      ...TransactionType.values.map((t) {
                        return Padding(
                          padding: const EdgeInsets.only(right: AppSpacing.sm),
                          child: FilterChip(
                            key: Key('filter_type_${t.value}'),
                            label: Text(t.label),
                            selected: _filterType == t,
                            onSelected: (selected) {
                              setState(() => _filterType = selected ? t : null);
                            },
                          ),
                        );
                      }),
                      if (accounts.isNotEmpty)
                        DropdownButton<String?>(
                          value: _filterAccountId,
                          hint: const Text('Tất cả ví'),
                          underline: const SizedBox.shrink(),
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('Tất cả ví'),
                            ),
                            ...accounts.map(
                              (a) => DropdownMenuItem<String?>(
                                value: a.id,
                                child: Text(a.name),
                              ),
                            ),
                          ],
                          onChanged: (val) {
                            setState(() => _filterAccountId = val);
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Danh sách giao dịch nhóm theo ngày
          Expanded(
            child: transactionsAsync.when(
              loading: () => const LoadingPlaceholder(),
              error: (err, _) => ErrorState(
                message: 'Lỗi tải giao dịch: $err',
                onRetry: () => ref.invalidate(activeTransactionsStreamProvider),
              ),
              data: (allTransactions) {
                final filtered = allTransactions.where((tx) {
                  if (_filterType != null && tx.type != _filterType) {
                    return false;
                  }
                  if (_filterAccountId != null &&
                      tx.accountId != _filterAccountId &&
                      tx.toAccountId != _filterAccountId) {
                    return false;
                  }
                  if (_searchQuery.isNotEmpty) {
                    final note = (tx.note ?? '').toLowerCase();
                    final catName = (categoryMap[tx.categoryId]?.name ?? '')
                        .toLowerCase();
                    final accName = (accountMap[tx.accountId]?.name ?? '')
                        .toLowerCase();
                    final toAccName = (accountMap[tx.toAccountId]?.name ?? '')
                        .toLowerCase();
                    if (!note.contains(_searchQuery) &&
                        !catName.contains(_searchQuery) &&
                        !accName.contains(_searchQuery) &&
                        !toAccName.contains(_searchQuery)) {
                      return false;
                    }
                  }
                  return true;
                }).toList();

                if (filtered.isEmpty) {
                  return Padding(
                    padding: AppSpacing.screenPadding,
                    child: EmptyState(
                      icon: Icons.receipt_long_outlined,
                      message: 'Không có giao dịch nào phù hợp.',
                      actionLabel: 'Thêm giao dịch',
                      onActionPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const TransactionFormScreen(),
                          ),
                        );
                      },
                    ),
                  );
                }

                final grouped = <DateTime, List<TransactionModel>>{};
                for (final tx in filtered) {
                  final day = _dateOnly(tx.transactionDate);
                  grouped.putIfAbsent(day, () => []).add(tx);
                }
                final sortedDays = grouped.keys.toList()
                  ..sort((a, b) => b.compareTo(a));

                return ListView.builder(
                  key: const PageStorageKey<String>('transactions_scroll'),
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.xxs,
                    AppSpacing.md,
                    96,
                  ),
                  itemCount: sortedDays.length,
                  itemBuilder: (context, dayIndex) {
                    final day = sortedDays[dayIndex];
                    final dayItems = grouped[day]!;

                    var dayIncome = 0;
                    var dayExpense = 0;
                    for (final item in dayItems) {
                      if (item.type == TransactionType.income) {
                        dayIncome += item.amount;
                      } else if (item.type == TransactionType.expense) {
                        dayExpense += item.amount;
                      }
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          margin: const EdgeInsets.symmetric(
                            vertical: AppSpacing.sm,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.calendar_today_outlined,
                                    size: 13,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    DateFormat('dd/MM/yyyy').format(day),
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                              Flexible(
                                child: Wrap(
                                  spacing: AppSpacing.sm,
                                  alignment: WrapAlignment.end,
                                  children: [
                                    if (dayIncome > 0)
                                      MoneyText(
                                        amount: dayIncome,
                                        type: TransactionType.income,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    if (dayExpense > 0)
                                      MoneyText(
                                        amount: dayExpense,
                                        type: TransactionType.expense,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        ...dayItems.map((tx) {
                          return _buildTransactionItem(
                            context,
                            tx,
                            accountMap,
                            categoryMap,
                          );
                        }),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionItem(
    BuildContext context,
    TransactionModel tx,
    Map<String, AccountModel> accountMap,
    Map<String, CategoryModel> categoryMap,
  ) {
    final accName = accountMap[tx.accountId]?.name ?? 'Ví';
    final toAccName = accountMap[tx.toAccountId]?.name ?? 'Ví đích';
    final cat = categoryMap[tx.categoryId];

    final String title;
    final String subtitle;
    final Color amountColor;
    final IconData leadingIcon;

    switch (tx.type) {
      case TransactionType.expense:
        title = cat?.name ?? 'Chi tiêu';
        subtitle = tx.note != null && tx.note!.isNotEmpty
            ? '${tx.note} • $accName'
            : accName;
        amountColor = AppColors.expenseFor(context);
        leadingIcon = Icons.arrow_upward;
      case TransactionType.income:
        title = cat?.name ?? 'Thu nhập';
        subtitle = tx.note != null && tx.note!.isNotEmpty
            ? '${tx.note} • $accName'
            : accName;
        amountColor = AppColors.incomeFor(context);
        leadingIcon = Icons.arrow_downward;
      case TransactionType.transfer:
        title = 'Chuyển khoản: $accName → $toAccName';
        subtitle = tx.note ?? 'Chuyển tiền nội bộ';
        amountColor = AppColors.infoFor(context);
        leadingIcon = Icons.swap_horiz;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Dismissible(
        key: Key('tx_item_${tx.id}'),
        direction: DismissDirection.endToStart,
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(
            color: AppColors.expense,
            borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          ),
          child: const Icon(Icons.delete_outline, color: AppColors.onPrimary),
        ),
        onDismissed: (_) async {
          final repo = ref.read(financeRepositoryProvider);
          final notifService = ref.read(budgetNotificationServiceProvider);
          final syncNotifier = ref.read(cloudSyncProvider.notifier);
          await repo.softDeleteTransaction(tx.id);
          if (tx.type == TransactionType.expense) {
            await notifService.checkAndNotifyBudgets(
              repository: repo,
              month: tx.transactionDate.month,
              year: tx.transactionDate.year,
            );
          }
          await syncNotifier.triggerAutoSyncIfEnabled();
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).clearSnackBars();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Đã xóa giao dịch "$title"'),
              action: SnackBarAction(
                label: 'Hoàn tác',
                onPressed: () async {
                  await repo.restoreTransaction(tx.id);
                  if (tx.type == TransactionType.expense) {
                    await notifService.checkAndNotifyBudgets(
                      repository: repo,
                      month: tx.transactionDate.month,
                      year: tx.transactionDate.year,
                    );
                  }
                  await syncNotifier.triggerAutoSyncIfEnabled();
                },
              ),
            ),
          );
        },
        child: AppCard(
          padding: EdgeInsets.zero,
          child: ListTile(
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      TransactionFormScreen(existingTransaction: tx),
                ),
              );
            },
            leading: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: (cat != null ? Color(cat.colorValue) : amountColor)
                    .withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                _categoryIcon(cat?.iconCode, leadingIcon),
                color: cat != null ? Color(cat.colorValue) : amountColor,
                size: 22,
              ),
            ),
            title: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(subtitle),
            trailing: MoneyText(
              amount: tx.amount,
              type: tx.type,
              style: const TextStyle(fontSize: 15),
            ),
          ),
        ),
      ),
    );
  }
}
