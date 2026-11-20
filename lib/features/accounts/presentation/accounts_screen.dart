import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/providers/finance_providers.dart';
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

class AccountsScreen extends ConsumerWidget {
  const AccountsScreen({super.key});

  static const List<IconData> _icons = [
    Icons.account_balance_wallet,
    Icons.account_balance,
    Icons.phone_android,
    Icons.credit_card,
    Icons.savings,
  ];

  IconData _iconFromCode(int code) {
    for (final icon in _icons) {
      if (icon.codePoint == code) {
        return icon;
      }
    }
    return Icons.account_balance_wallet;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(appLocaleProvider);
    final accountsState = ref.watch(accountsWithBalanceProvider);
    final archivedAccountsAsync = ref.watch(archivedAccountsStreamProvider);
    final archivedAccounts =
        archivedAccountsAsync.value ?? const <AccountModel>[];

    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.accountsTitle(locale))),
      body: accountsState.when(
        loading: () => const LoadingPlaceholder(),
        error: (err, _) => ErrorState(
          message: 'Lỗi tải dữ liệu ví: $err',
          onRetry: () => ref.invalidate(activeAccountsStreamProvider),
        ),
        data: (data) {
          final accounts = data.items;

          return ListView(
            padding: AppSpacing.screenPadding,
            children: [
              // Thẻ Tổng tài sản (Hero Emerald Gradient)
              HeroBalanceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Tổng tài sản',
                      style: TextStyle(
                        color: AppColors.onBalanceCardMuted,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      CurrencyFormatter.formatVnd(data.totalBalance),
                      style: AppTheme.tabularStyle(
                        Theme.of(context).textTheme.headlineMedium,
                      ).copyWith(color: AppColors.onBalanceCard),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: AppColors.onPrimary,
                              minimumSize: const Size(
                                0,
                                AppSpacing.minTouchTarget,
                              ),
                            ),
                            onPressed: () =>
                                _showAccountDialog(context, ref, null),
                            icon: const Icon(Icons.add),
                            label: const Text('Thêm ví'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton.tonalIcon(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.onBalanceCardOverlay,
                              foregroundColor: AppColors.onBalanceCard,
                              minimumSize: const Size(
                                0,
                                AppSpacing.minTouchTarget,
                              ),
                            ),
                            onPressed: accounts.length < 2
                                ? null
                                : () => _showTransferDialog(
                                    context,
                                    ref,
                                    accounts.map((e) => e.account).toList(),
                                  ),
                            icon: const Icon(Icons.swap_horiz),
                            label: const Text('Chuyển tiền'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              SectionHeader(title: 'Danh sách ví (${accounts.length})'),
              const SizedBox(height: 12),
              if (accounts.isEmpty)
                EmptyState(
                  icon: Icons.account_balance_wallet_outlined,
                  message: 'Chưa có ví nào. Hãy bấm "Thêm ví".',
                  actionLabel: 'Thêm ví',
                  onActionPressed: () => _showAccountDialog(context, ref, null),
                ),
              ...accounts.map((item) {
                final acc = item.account;
                final balance = item.balance;
                final color = Color(acc.colorValue);

                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: AppCard(
                    padding: EdgeInsets.zero,
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                      leading: CircleAvatar(
                        backgroundColor: color.withValues(alpha: 0.15),
                        foregroundColor: color,
                        child: Icon(_iconFromCode(acc.iconCode)),
                      ),
                      title: Text(
                        acc.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(acc.type.label),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            CurrencyFormatter.formatVnd(balance),
                            style:
                                AppTheme.tabularStyle(
                                  const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ).copyWith(
                                  color: balance < 0
                                      ? AppColors.expenseFor(context)
                                      : AppColors.incomeFor(context),
                                ),
                          ),
                          PopupMenuButton<String>(
                            tooltip: 'Tùy chọn ví',
                            onSelected: (value) async {
                              if (value == 'edit') {
                                await _showAccountDialog(context, ref, acc);
                              } else if (value == 'delete') {
                                await _confirmDeleteOrArchiveAccount(
                                  context,
                                  ref,
                                  acc,
                                );
                              }
                            },
                            itemBuilder: (context) => const [
                              PopupMenuItem(
                                value: 'edit',
                                child: Text('Chỉnh sửa ví'),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text('Xóa / Lưu trữ ví'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
              if (archivedAccounts.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                SectionHeader(
                  title:
                      '${AppStrings.archivedAccountsTitle(locale)} (${archivedAccounts.length})',
                ),
                const SizedBox(height: 12),
                ...archivedAccounts.map((acc) {
                  final color = Color(acc.colorValue);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: AppCard(
                      padding: EdgeInsets.zero,
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: color.withValues(alpha: 0.12),
                          foregroundColor: color,
                          child: Icon(_iconFromCode(acc.iconCode)),
                        ),
                        title: Text(acc.name),
                        subtitle: Text(acc.type.label),
                        trailing: TextButton(
                          key: Key('restore_account_${acc.id}'),
                          onPressed: () async {
                            await ref
                                .read(financeRepositoryProvider)
                                .restoreAccount(acc.id);
                            await ref
                                .read(cloudSyncProvider.notifier)
                                .triggerAutoSyncIfEnabled();
                          },
                          child: Text(AppStrings.restoreLabel(locale)),
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmDeleteOrArchiveAccount(
    BuildContext context,
    WidgetRef ref,
    AccountModel account,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xác nhận xóa / lưu trữ ví'),
        content: Text(
          'Bạn có muốn xóa ví "${account.name}" không?\n'
          'Nếu ví đã có giao dịch phát sinh, hệ thống sẽ chuyển ví vào trạng thái lưu trữ để bảo toàn lịch sử.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.expenseFor(ctx),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Đồng ý'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      await ref
          .read(financeRepositoryProvider)
          .deleteOrArchiveAccount(account.id);
      await ref.read(cloudSyncProvider.notifier).triggerAutoSyncIfEnabled();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã xóa / lưu trữ ví "${account.name}"')),
        );
      }
    }
  }

  Future<void> _showAccountDialog(
    BuildContext context,
    WidgetRef ref,
    AccountModel? existing,
  ) async {
    final nameController = TextEditingController(text: existing?.name ?? '');
    final initialBalanceController = TextEditingController(
      text: existing != null ? existing.initialBalance.toString() : '0',
    );
    var selectedType = existing?.type ?? AccountType.cash;
    var selectedColor = existing?.colorValue ?? AppColors.accountPalette.first;
    var selectedIconCode = existing?.iconCode ?? _icons.first.codePoint;
    String? errorText;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setState) {
            return AlertDialog(
              title: Text(existing == null ? 'Thêm ví mới' : 'Chỉnh sửa ví'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      key: const Key('account_name_input'),
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Tên ví',
                        hintText: 'Ví dụ: Tiền mặt, Vietcombank, MoMo',
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<AccountType>(
                      initialValue: selectedType,
                      decoration: const InputDecoration(labelText: 'Loại ví'),
                      items: AccountType.values
                          .map(
                            (t) => DropdownMenuItem(
                              value: t,
                              child: Text(t.label),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => selectedType = val);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const Key('account_initial_balance_input'),
                      controller: initialBalanceController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: 'Số dư ban đầu (₫)',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    const Text('Màu sắc'),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      children: AppColors.accountPalette.map((colorVal) {
                        final isSelected = selectedColor == colorVal;
                        return InkWell(
                          onTap: () => setState(() => selectedColor = colorVal),
                          child: CircleAvatar(
                            radius: 16,
                            backgroundColor: Color(colorVal),
                            child: isSelected
                                ? const Icon(
                                    Icons.check,
                                    size: 16,
                                    color: AppColors.onPrimary,
                                  )
                                : null,
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    const Text('Biểu tượng'),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      children: _icons.map((icon) {
                        final isSelected = selectedIconCode == icon.codePoint;
                        return IconButton.filledTonal(
                          tooltip: 'Chọn biểu tượng ví',
                          isSelected: isSelected,
                          onPressed: () =>
                              setState(() => selectedIconCode = icon.codePoint),
                          icon: Icon(icon),
                        );
                      }).toList(),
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
                  key: const Key('save_account_button'),
                  onPressed: () async {
                    final name = nameController.text.trim();
                    if (name.isEmpty) {
                      setState(() => errorText = 'Vui lòng nhập tên ví');
                      return;
                    }
                    final initBalance =
                        int.tryParse(initialBalanceController.text.trim()) ?? 0;
                    final now = DateTime.now();
                    final model = AccountModel(
                      id: existing?.id ?? const Uuid().v4(),
                      name: name,
                      type: selectedType,
                      initialBalance: initBalance,
                      colorValue: selectedColor,
                      iconCode: selectedIconCode,
                      isArchived: existing?.isArchived ?? false,
                      createdAt: existing?.createdAt ?? now,
                      updatedAt: now,
                    );
                    await ref
                        .read(financeRepositoryProvider)
                        .saveAccount(model);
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

  Future<void> _showTransferDialog(
    BuildContext context,
    WidgetRef ref,
    List<AccountModel> accounts,
  ) async {
    var fromAccountId = accounts.first.id;
    var toAccountId = accounts[1].id;
    final amountController = TextEditingController();
    final noteController = TextEditingController();
    var selectedDate = DateTime.now();
    String? errorText;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setState) {
            return AlertDialog(
              title: const Text('Chuyển tiền giữa các ví'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: fromAccountId,
                      decoration: const InputDecoration(labelText: 'Từ ví'),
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
                          setState(() => fromAccountId = val);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: toAccountId,
                      decoration: const InputDecoration(labelText: 'Đến ví'),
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
                          setState(() => toAccountId = val);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const Key('transfer_amount_input'),
                      controller: amountController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: 'Số tiền chuyển (₫)',
                      ),
                    ),
                    const SizedBox(height: 12),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Ngày chuyển'),
                      subtitle: Text(
                        DateFormat('dd/MM/yyyy').format(selectedDate),
                      ),
                      trailing: const Icon(Icons.calendar_today_outlined),
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: selectedDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2100),
                        );
                        if (picked != null) {
                          setState(() => selectedDate = picked);
                        }
                      },
                    ),
                    TextField(
                      controller: noteController,
                      decoration: const InputDecoration(
                        labelText: 'Ghi chú (tùy chọn)',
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
                  key: const Key('submit_transfer_button'),
                  onPressed: () async {
                    final amount =
                        int.tryParse(amountController.text.trim()) ?? 0;
                    final validationError =
                        FinanceCalculator.validateTransaction(
                          type: TransactionType.transfer,
                          amount: amount,
                          accountId: fromAccountId,
                          toAccountId: toAccountId,
                          transactionDate: selectedDate,
                        );
                    if (validationError != null) {
                      setState(() => errorText = validationError);
                      return;
                    }

                    final repo = ref.read(financeRepositoryProvider);
                    final existingTx = await repo.getActiveTransactions();
                    final sourceAcc = accounts.firstWhere(
                      (a) => a.id == fromAccountId,
                    );

                    final willNegative =
                        FinanceCalculator.willCauseNegativeBalance(
                          account: sourceAcc,
                          existingTransactions: existingTx,
                          spendAmount: amount,
                        );

                    if (willNegative && ctx.mounted) {
                      final proceed = await showDialog<bool>(
                        context: ctx,
                        builder: (warnCtx) => AlertDialog(
                          title: const Text('Cảnh báo số dư âm'),
                          content: Text(
                            'Giao dịch chuyển ${CurrencyFormatter.formatVnd(amount)} sẽ làm số dư ví "${sourceAcc.name}" bị âm. Bạn có chắc muốn tiếp tục?',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(warnCtx).pop(false),
                              child: const Text('Hủy'),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.warningFor(warnCtx),
                              ),
                              onPressed: () => Navigator.of(warnCtx).pop(true),
                              child: const Text('Vẫn chuyển'),
                            ),
                          ],
                        ),
                      );
                      if (proceed != true) return;
                    }

                    final now = DateTime.now();
                    final tx = TransactionModel(
                      id: const Uuid().v4(),
                      type: TransactionType.transfer,
                      amount: amount,
                      accountId: fromAccountId,
                      toAccountId: toAccountId,
                      categoryId: null,
                      transactionDate: selectedDate,
                      note: noteController.text.trim().isEmpty
                          ? 'Chuyển khoản giữa ví'
                          : noteController.text.trim(),
                      createdAt: now,
                      updatedAt: now,
                    );

                    await repo.saveTransaction(tx);
                    await ref
                        .read(cloudSyncProvider.notifier)
                        .triggerAutoSyncIfEnabled();
                    if (ctx.mounted) {
                      Navigator.of(ctx).pop();
                    }
                  },
                  child: const Text('Xác nhận chuyển'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
