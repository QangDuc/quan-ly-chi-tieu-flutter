import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/providers/finance_providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/state_widgets.dart';
import '../../../data/repositories/drift_finance_repository.dart';
import '../../../domain/models/domain_models.dart';
import '../services/recurring_transaction_service.dart';

class RecurringRulesScreen extends ConsumerWidget {
  const RecurringRulesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rulesAsync = ref.watch(activeRecurringRulesStreamProvider);
    final accountsAsync = ref.watch(activeAccountsStreamProvider);
    final categoriesAsync = ref.watch(activeCategoriesStreamProvider);

    final accounts = accountsAsync.value ?? const <AccountModel>[];
    final categories = categoriesAsync.value ?? const <CategoryModel>[];
    final accountMap = {for (final a in accounts) a.id: a};
    final categoryMap = {for (final c in categories) c.id: c};

    final dateFmt = DateFormat('dd/MM/yyyy');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Giao dịch định kỳ'),
        actions: [
          TextButton.icon(
            key: const Key('run_due_rules_button'),
            onPressed: () async {
              final repo = ref.read(financeRepositoryProvider);
              final refDate = ref.read(currentReferenceDateProvider);
              final deactivatedReasons = <String>[];
              final created = await RecurringTransactionService.processDueRules(
                repository: repo,
                now: refDate,
                onRuleDeactivated: (_, reason) {
                  deactivatedReasons.add(reason);
                },
              );
              if (context.mounted) {
                final String message;
                if (deactivatedReasons.isNotEmpty) {
                  message =
                      'Đã tạm dừng ${deactivatedReasons.length} quy tắc do ví/danh mục đã lưu trữ hoặc xóa.';
                } else if (created.isEmpty) {
                  message = 'Chưa có giao dịch định kỳ nào đến hạn.';
                } else {
                  message =
                      'Đã tự động tạo ${created.length} giao dịch định kỳ đến hạn!';
                }
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(message)));
              }
            },
            icon: const Icon(Icons.play_circle_outline),
            label: const Text('Chạy đến hạn'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add_recurring_rule_fab'),
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        onPressed: accounts.isEmpty || categories.isEmpty
            ? null
            : () => _showRuleDialog(
                context: context,
                ref: ref,
                accounts: accounts,
                categories: categories,
                existing: null,
              ),
        icon: const Icon(Icons.add),
        label: const Text('Thêm định kỳ'),
      ),
      body: rulesAsync.when(
        loading: () => const LoadingPlaceholder(),
        error: (err, _) => ErrorState(
          message: 'Lỗi tải dữ liệu: $err',
          onRetry: () => ref.invalidate(activeRecurringRulesStreamProvider),
        ),
        data: (rules) {
          if (rules.isEmpty) {
            return Padding(
              padding: AppSpacing.screenPadding,
              child: EmptyState(
                icon: Icons.repeat,
                message: 'Chưa có quy tắc giao dịch định kỳ nào.\nHãy bấm "Thêm định kỳ" để tự động ghi nhận tiền nhà, hóa đơn, lương...',
                actionLabel: 'Thêm định kỳ',
                onActionPressed: accounts.isEmpty || categories.isEmpty
                    ? null
                    : () => _showRuleDialog(
                        context: context,
                        ref: ref,
                        accounts: accounts,
                        categories: categories,
                        existing: null,
                      ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              96,
            ),
            itemCount: rules.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final rule = rules[index];
              final cat = categoryMap[rule.categoryId];
              final acc = accountMap[rule.accountId];
              final color = rule.type == TransactionType.expense
                  ? AppColors.expenseFor(context)
                  : AppColors.incomeFor(context);

              return AppCard(
                padding: EdgeInsets.zero,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: color.withValues(alpha: 0.15),
                    foregroundColor: color,
                    child: Icon(
                      rule.type == TransactionType.expense
                          ? Icons.repeat
                          : Icons.autorenew,
                    ),
                  ),
                  title: Text(
                    rule.note?.isNotEmpty == true
                        ? rule.note!
                        : (cat?.name ?? rule.type.label),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${rule.frequency.label} • Ví: ${acc?.name ?? ''} • Kỳ tới: ${dateFmt.format(rule.nextRunDate)}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MoneyText(amount: rule.amount, type: rule.type),
                      IconButton(
                        tooltip: 'Xóa quy tắc',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          await ref
                              .read(financeRepositoryProvider)
                              .softDeleteRecurringRule(rule.id);
                        },
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _showRuleDialog({
    required BuildContext context,
    required WidgetRef ref,
    required List<AccountModel> accounts,
    required List<CategoryModel> categories,
    required RecurringRuleModel? existing,
  }) async {
    var selectedType = existing?.type ?? TransactionType.expense;
    var selectedAccountId = existing?.accountId ?? accounts.first.id;
    var selectedFrequency = existing?.frequency ?? RecurringFrequency.monthly;
    final DateTime nextRunDate =
        existing?.nextRunDate ?? ref.read(currentReferenceDateProvider);
    final amountController = TextEditingController(
      text: existing != null ? existing.amount.toString() : '',
    );
    final noteController = TextEditingController(text: existing?.note ?? '');
    String? errorText;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setState) {
            final filteredCats = categories.where((c) {
              return selectedType == TransactionType.expense
                  ? c.type == CategoryType.expense
                  : c.type == CategoryType.income;
            }).toList();
            final selectedCatId = filteredCats.isNotEmpty
                ? filteredCats.first.id
                : null;

            return AlertDialog(
              title: const Text('Thiết lập giao dịch định kỳ'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<TransactionType>(
                      initialValue: selectedType,
                      decoration: const InputDecoration(
                        labelText: 'Loại giao dịch',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: TransactionType.expense,
                          child: Text('Chi tiêu định kỳ'),
                        ),
                        DropdownMenuItem(
                          value: TransactionType.income,
                          child: Text('Thu nhập định kỳ'),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => selectedType = val);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const Key('recurring_amount_input'),
                      controller: amountController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: 'Số tiền (₫)',
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<RecurringFrequency>(
                      initialValue: selectedFrequency,
                      decoration: const InputDecoration(labelText: 'Chu kỳ'),
                      items: RecurringFrequency.values
                          .map(
                            (f) => DropdownMenuItem(
                              value: f,
                              child: Text(f.label),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => selectedFrequency = val);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: selectedAccountId,
                      decoration: const InputDecoration(labelText: 'Ví'),
                      items: accounts
                          .map(
                            (a) => DropdownMenuItem(
                              value: a.id,
                              child: Text(a.name),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => selectedAccountId = val);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const Key('recurring_note_input'),
                      controller: noteController,
                      decoration: const InputDecoration(
                        labelText: 'Ghi chú (ví dụ: Tiền thuê nhà)',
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
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Hủy'),
                ),
                FilledButton(
                  key: const Key('save_recurring_rule_button'),
                  onPressed: () async {
                    final amount =
                        int.tryParse(amountController.text.trim()) ?? 0;
                    if (amount <= 0) {
                      setState(() => errorText = 'Số tiền phải lớn hơn 0');
                      return;
                    }
                    final now = DateTime.now();
                    final rule = RecurringRuleModel(
                      id: existing?.id ?? const Uuid().v4(),
                      type: selectedType,
                      amount: amount,
                      accountId: selectedAccountId,
                      categoryId: selectedCatId,
                      note: noteController.text.trim().isEmpty
                          ? null
                          : noteController.text.trim(),
                      frequency: selectedFrequency,
                      nextRunDate: nextRunDate,
                      isActive: true,
                      createdAt: existing?.createdAt ?? now,
                      updatedAt: now,
                    );
                    await ref
                        .read(financeRepositoryProvider)
                        .saveRecurringRule(rule);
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
