import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/providers/finance_providers.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/repositories/drift_finance_repository.dart';
import '../../../domain/models/domain_models.dart';
import 'recurring_rules_screen.dart';
import 'transaction_form_screen.dart';

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  TransactionType? _filterType;
  String? _filterAccountId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  DateTime _dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  @override
  Widget build(BuildContext context) {
    final transactionsAsync = ref.watch(activeTransactionsStreamProvider);
    final accountsAsync = ref.watch(activeAccountsStreamProvider);
    final categoriesAsync = ref.watch(activeCategoriesStreamProvider);

    final accounts = accountsAsync.value ?? const <AccountModel>[];
    final categories = categoriesAsync.value ?? const <CategoryModel>[];

    final accountMap = {for (final a in accounts) a.id: a};
    final categoryMap = {for (final c in categories) c.id: c};

    return Scaffold(
      appBar: AppBar(
        title: const Text('Giao dịch'),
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
          // Thanh tìm kiếm và Bộ lọc
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Column(
              children: [
                TextField(
                  key: const Key('transaction_search_input'),
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Tìm theo ghi chú, danh mục, ví...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onChanged: (val) {
                    setState(() => _searchQuery = val.trim().toLowerCase());
                  },
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        label: const Text('Tất cả'),
                        selected: _filterType == null,
                        onSelected: (_) => setState(() => _filterType = null),
                      ),
                      const SizedBox(width: 8),
                      ...TransactionType.values.map((t) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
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
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Lỗi tải giao dịch: $err')),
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
                  return const Center(
                    child: Text('Không có giao dịch nào phù hợp.'),
                  );
                }

                // Nhóm theo ngày giảm dần
                final grouped = <DateTime, List<TransactionModel>>{};
                for (final tx in filtered) {
                  final day = _dateOnly(tx.transactionDate);
                  grouped.putIfAbsent(day, () => []).add(tx);
                }
                final sortedDays = grouped.keys.toList()
                  ..sort((a, b) => b.compareTo(a));

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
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
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                DateFormat('dd/MM/yyyy').format(day),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                  color: AppColors.textSecondaryLight,
                                ),
                              ),
                              Row(
                                children: [
                                  if (dayIncome > 0)
                                    Text(
                                      '+${CurrencyFormatter.formatVnd(dayIncome)}',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.income,
                                      ),
                                    ),
                                  if (dayIncome > 0 && dayExpense > 0)
                                    const SizedBox(width: 8),
                                  if (dayExpense > 0)
                                    Text(
                                      '-${CurrencyFormatter.formatVnd(dayExpense)}',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.expense,
                                      ),
                                    ),
                                ],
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
                        const SizedBox(height: 8),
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
    final String amountPrefix;
    final IconData leadingIcon;

    switch (tx.type) {
      case TransactionType.expense:
        title = cat?.name ?? 'Chi tiêu';
        subtitle = tx.note != null && tx.note!.isNotEmpty
            ? '${tx.note} • $accName'
            : accName;
        amountColor = AppColors.expense;
        amountPrefix = '-';
        leadingIcon = Icons.arrow_upward;
      case TransactionType.income:
        title = cat?.name ?? 'Thu nhập';
        subtitle = tx.note != null && tx.note!.isNotEmpty
            ? '${tx.note} • $accName'
            : accName;
        amountColor = AppColors.income;
        amountPrefix = '+';
        leadingIcon = Icons.arrow_downward;
      case TransactionType.transfer:
        title = 'Chuyển khoản: $accName → $toAccName';
        subtitle = tx.note ?? 'Chuyển tiền nội bộ';
        amountColor = AppColors.info;
        amountPrefix = '';
        leadingIcon = Icons.swap_horiz;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Dismissible(
        key: Key('tx_item_${tx.id}'),
        direction: DismissDirection.endToStart,
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(
            color: AppColors.expense,
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Icon(Icons.delete_outline, color: Colors.white),
        ),
        onDismissed: (_) async {
          final repo = ref.read(financeRepositoryProvider);
          await repo.softDeleteTransaction(tx.id);
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).clearSnackBars();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Đã xóa giao dịch "$title"'),
              action: SnackBarAction(
                label: 'Hoàn tác',
                onPressed: () {
                  repo.restoreTransaction(tx.id);
                },
              ),
            ),
          );
        },
        child: Card(
          child: ListTile(
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      TransactionFormScreen(existingTransaction: tx),
                ),
              );
            },
            leading: CircleAvatar(
              backgroundColor: amountColor.withValues(alpha: 0.15),
              foregroundColor: amountColor,
              child: Icon(leadingIcon),
            ),
            title: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(subtitle),
            trailing: Text(
              '$amountPrefix${CurrencyFormatter.formatVnd(tx.amount)}',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 15,
                color: amountColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
