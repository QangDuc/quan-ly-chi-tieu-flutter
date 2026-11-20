import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/providers/finance_providers.dart';
import '../../../core/services/budget_notification_service.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/app_card.dart';
import '../../../data/repositories/drift_finance_repository.dart';
import '../../../domain/models/domain_models.dart';
import '../../../domain/services/finance_calculator.dart';
import '../../cloud_sync/services/supabase_sync_service.dart';
import '../services/receipt_ocr_service.dart';
import 'widgets/amount_keypad.dart';

class TransactionFormScreen extends ConsumerStatefulWidget {
  final TransactionModel? existingTransaction;

  const TransactionFormScreen({super.key, this.existingTransaction});

  @override
  ConsumerState<TransactionFormScreen> createState() =>
      _TransactionFormScreenState();
}

class _TransactionFormScreenState extends ConsumerState<TransactionFormScreen> {
  late TransactionType _selectedType;
  late String _expression;
  String? _selectedAccountId;
  String? _selectedToAccountId;
  String? _selectedCategoryId;
  late DateTime _selectedDate;
  late final TextEditingController _noteController;
  final FocusNode _noteFocusNode = FocusNode();
  bool _showKeypad = true;
  bool _hasInteractedWithAmount = false;

  @override
  void initState() {
    super.initState();
    final tx = widget.existingTransaction;
    _selectedType = tx?.type ?? TransactionType.expense;
    _expression = tx != null ? tx.amount.toString() : '';
    _selectedAccountId = tx?.accountId;
    _selectedToAccountId = tx?.toAccountId;
    _selectedCategoryId = tx?.categoryId;
    _selectedDate = tx?.transactionDate ?? DateTime.now();
    _noteController = TextEditingController(text: tx?.note ?? '');
    _noteFocusNode.addListener(() {
      if (_noteFocusNode.hasFocus && _showKeypad) {
        setState(() => _showKeypad = false);
      }
    });
  }

  @override
  void dispose() {
    _noteFocusNode.dispose();
    _noteController.dispose();
    super.dispose();
  }

  int get _evaluatedAmount => AmountExpressionEvaluator.evaluate(_expression);

  Color _typeColor(BuildContext context) {
    switch (_selectedType) {
      case TransactionType.expense:
        return AppColors.expenseFor(context);
      case TransactionType.income:
        return AppColors.incomeFor(context);
      case TransactionType.transfer:
        return AppColors.infoFor(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accountsAsync = ref.watch(activeAccountsStreamProvider);
    final categoriesAsync = ref.watch(activeCategoriesStreamProvider);

    final accounts = accountsAsync.value ?? const <AccountModel>[];
    final allCategories = categoriesAsync.value ?? const <CategoryModel>[];

    if (_selectedAccountId == null && accounts.isNotEmpty) {
      _selectedAccountId = accounts.first.id;
    }
    if (_selectedType == TransactionType.transfer &&
        _selectedToAccountId == null &&
        accounts.length >= 2) {
      _selectedToAccountId = accounts
          .firstWhere(
            (a) => a.id != _selectedAccountId,
            orElse: () => accounts.last,
          )
          .id;
    }

    final filteredCategories = allCategories.where((c) {
      if (_selectedType == TransactionType.expense) {
        return c.type == CategoryType.expense;
      } else if (_selectedType == TransactionType.income) {
        return c.type == CategoryType.income;
      }
      return false;
    }).toList();

    if (_selectedType != TransactionType.transfer) {
      final isCurrentValid = filteredCategories.any(
        (c) => c.id == _selectedCategoryId,
      );
      if (!isCurrentValid) {
        _selectedCategoryId = filteredCategories.isNotEmpty
            ? filteredCategories.first.id
            : null;
      }
    } else {
      _selectedCategoryId = null;
    }

    final amount = _evaluatedAmount;
    final accountId = _selectedAccountId ?? '';
    final toAccountId = _selectedType == TransactionType.transfer
        ? _selectedToAccountId
        : null;
    final categoryId = _selectedType == TransactionType.transfer
        ? null
        : _selectedCategoryId;

    // Kiểm tra hợp lệ trực tiếp để hiện lỗi ngay dưới trường & bật/tắt nút Lưu
    final String? amountError = (_hasInteractedWithAmount && amount <= 0)
        ? 'Số tiền giao dịch phải lớn hơn 0'
        : null;
    final String? transferAccountError =
        (_selectedType == TransactionType.transfer &&
            accounts.isNotEmpty &&
            accountId == toAccountId)
        ? 'Ví nguồn và ví đích không được trùng nhau'
        : null;
    final String? categoryError =
        (_selectedType != TransactionType.transfer &&
            filteredCategories.isNotEmpty &&
            categoryId == null)
        ? 'Vui lòng chọn danh mục thu/chi'
        : null;

    final validationError = FinanceCalculator.validateTransaction(
      type: _selectedType,
      amount: amount,
      accountId: accountId,
      toAccountId: toAccountId,
      categoryId: categoryId,
      transactionDate: _selectedDate,
    );
    final isFormValid = validationError == null;

    final locale = ref.watch(appLocaleProvider);
    final isEditing = widget.existingTransaction != null;
    final accentColor = _typeColor(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isEditing
              ? AppStrings.editTransactionTitle(locale)
              : AppStrings.addTransactionTitle(locale),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: FilledButton.tonalIcon(
              key: const Key('scan_receipt_button'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, AppSpacing.minTouchTarget),
              ),
              onPressed: () {
                FocusScope.of(context).unfocus();
                _showOcrSourceSheet(context);
              },
              icon: const Icon(Icons.document_scanner_outlined, size: 18),
              label: Text(AppStrings.scanReceiptLabel(locale)),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: AppSpacing.screenPadding,
        children: [
          // 1. Chọn loại giao dịch: Chi / Thu / Chuyển khoản
          SegmentedButton<TransactionType>(
            showSelectedIcon: false,
            style: const ButtonStyle(
              visualDensity: VisualDensity.compact,
              padding: WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 6, vertical: 10),
              ),
              textStyle: WidgetStatePropertyAll(
                TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
            segments: const [
              ButtonSegment(
                value: TransactionType.expense,
                label: Text('Chi tiêu', maxLines: 1),
              ),
              ButtonSegment(
                value: TransactionType.income,
                label: Text('Thu nhập', maxLines: 1),
              ),
              ButtonSegment(
                value: TransactionType.transfer,
                label: Text('Chuyển khoản', maxLines: 1),
              ),
            ],
            selected: {_selectedType},
            onSelectionChanged: (selection) {
              setState(() {
                _selectedType = selection.first;
              });
            },
          ),
          const SizedBox(height: AppSpacing.md),

          // 2. Khung hiển thị Số tiền lớn ở trên và Biểu thức đang tính
          InkWell(
            onTap: () {
              FocusScope.of(context).unfocus();
              setState(() => _showKeypad = !_showKeypad);
            },
            borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
            child: AnimatedContainer(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              padding: AppSpacing.cardPadding,
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
                border: Border.all(
                  width: 1.5,
                  color: amountError != null
                      ? theme.colorScheme.error
                      : accentColor.withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Số tiền (${_selectedType.label})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: accentColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Icon(
                        _showKeypad
                            ? Icons.keyboard_hide_outlined
                            : Icons.calculate_outlined,
                        size: 20,
                        color: accentColor,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (_expression.contains('+') || _expression.contains('-'))
                    Text(
                      AmountExpressionEvaluator.formatExpression(_expression),
                      key: const Key('expression_display_text'),
                      style: AppTheme.tabularStyle(theme.textTheme.bodyLarge)
                          .copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  Text(
                    CurrencyFormatter.formatVnd(amount),
                    key: const Key('evaluated_amount_text'),
                    style: AppTheme.tabularStyle(theme.textTheme.headlineMedium)
                        .copyWith(color: accentColor),
                  ),
                ],
              ),
            ),
          ),
          if (amountError != null) ...[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              amountError,
              style: TextStyle(
                color: theme.colorScheme.error,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],

          if (_showKeypad) ...[
            const SizedBox(height: AppSpacing.sm),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [50000, 100000, 200000, 500000].map((preset) {
                  return Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.sm),
                    child: ActionChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(
                        '+${CurrencyFormatter.formatNumber(preset)}',
                        style: AppTheme.tabularStyle(
                          const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      onPressed: () {
                        FocusScope.of(context).unfocus();
                        final nextAmount = _evaluatedAmount + preset;
                        setState(() {
                          _hasInteractedWithAmount = true;
                          _expression = nextAmount.toString();
                        });
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            AmountKeypad(
              expression: _expression,
              onExpressionChanged: (newExp) {
                setState(() {
                  _hasInteractedWithAmount = true;
                  _expression = newExp;
                });
              },
            ),
          ],

          const SizedBox(height: AppSpacing.md),

          // 3. Chọn Ví nguồn (và Ví đích nếu là Chuyển khoản)
          if (accounts.isNotEmpty)
            DropdownButtonFormField<String>(
              key: ValueKey('source_acc_$_selectedAccountId'),
              initialValue: _selectedAccountId,
              decoration: InputDecoration(
                labelText: _selectedType == TransactionType.transfer
                    ? 'Từ ví (Ví nguồn)'
                    : 'Ví giao dịch',
              ),
              items: accounts
                  .map(
                    (a) => DropdownMenuItem(value: a.id, child: Text(a.name)),
                  )
                  .toList(),
              onChanged: (val) {
                FocusScope.of(context).unfocus();
                setState(() => _selectedAccountId = val);
              },
            ),

          if (_selectedType == TransactionType.transfer &&
              accounts.isNotEmpty) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey('dest_acc_$_selectedToAccountId'),
              initialValue: _selectedToAccountId,
              decoration: const InputDecoration(labelText: 'Đến ví (Ví đích)'),
              items: accounts
                  .map(
                    (a) => DropdownMenuItem(value: a.id, child: Text(a.name)),
                  )
                  .toList(),
              onChanged: (val) {
                FocusScope.of(context).unfocus();
                setState(() => _selectedToAccountId = val);
              },
            ),
            if (transferAccountError != null) ...[
              const SizedBox(height: AppSpacing.xxs),
              Text(
                transferAccountError,
                style: TextStyle(
                  color: theme.colorScheme.error,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],

          // 4. Chọn Danh mục (ChoiceChip, chỉ hiện khi là Chi hoặc Thu)
          if (_selectedType != TransactionType.transfer) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              _selectedType == TransactionType.expense
                  ? 'Danh mục Chi tiêu'
                  : 'Danh mục Thu nhập',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: filteredCategories.map((cat) {
                final isSelected = cat.id == _selectedCategoryId;
                return ChoiceChip(
                  key: Key('cat_chip_${cat.id}'),
                  label: Text(cat.name),
                  selected: isSelected,
                  onSelected: (_) {
                    FocusScope.of(context).unfocus();
                    setState(() => _selectedCategoryId = cat.id);
                  },
                );
              }).toList(),
            ),
            if (categoryError != null) ...[
              const SizedBox(height: AppSpacing.xxs),
              Text(
                categoryError,
                style: TextStyle(
                  color: theme.colorScheme.error,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],

          const SizedBox(height: AppSpacing.md),

          // 5. Chọn Ngày giao dịch
          AppCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.calendar_today_outlined),
              title: const Text('Ngày giao dịch'),
              subtitle: Text(DateFormat('dd/MM/yyyy').format(_selectedDate)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                FocusScope.of(context).unfocus();
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _selectedDate,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2100),
                );
                if (picked != null) {
                  setState(() => _selectedDate = picked);
                }
              },
            ),
          ),

          const SizedBox(height: 12),

          // 6. Ghi chú
          TextField(
            key: const Key('transaction_note_input'),
            controller: _noteController,
            focusNode: _noteFocusNode,
            decoration: const InputDecoration(
              labelText: 'Ghi chú',
              hintText: 'Nhập nội dung giao dịch...',
            ),
          ),

          const SizedBox(height: 20),

          // Nút Lưu bị vô hiệu hóa cho đến khi form hợp lệ
          FilledButton.icon(
            key: const Key('save_transaction_button'),
            onPressed: isFormValid
                ? () => _handleSave(context, accounts)
                : null,
            icon: const Icon(Icons.check),
            label: Text(isEditing ? 'Cập nhật giao dịch' : 'Lưu giao dịch'),
          ),
        ],
      ),
    );
  }

  Future<void> _showOcrSourceSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: const Text('Chụp ảnh hóa đơn (Camera)'),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await _scanWithMlKit(context, ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Chọn ảnh hóa đơn từ thư viện'),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await _scanWithMlKit(context, ImageSource.gallery);
                },
              ),
              ListTile(
                key: const Key('ocr_paste_text_option'),
                leading: const Icon(Icons.text_snippet_outlined),
                title: const Text('Nhập / Dán văn bản hóa đơn để trích xuất'),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await _showPasteReceiptTextDialog(context);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _scanWithMlKit(BuildContext context, ImageSource source) async {
    try {
      final result = await ReceiptOcrService.scanFromImageSource(source);
      if (result != null && context.mounted) {
        await _showConfirmOcrResultDialog(context, result);
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi nhận diện hóa đơn ML Kit: $e')),
        );
      }
    }
  }

  Future<void> _showPasteReceiptTextDialog(BuildContext context) async {
    final textController = TextEditingController(
      text: 'SIÊU THỊ CO.OPMART\nNgày: 16/11/2026\nSữa tươi: 45.000\nBánh mì: 35.000\nThành tiền: 280.000 đ',
    );

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Trích xuất hóa đơn OCR'),
        content: TextField(
          key: const Key('ocr_raw_text_input'),
          controller: textController,
          maxLines: 6,
          decoration: const InputDecoration(
            labelText: 'Nội dung văn bản hóa đơn',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Hủy'),
          ),
          FilledButton(
            key: const Key('parse_ocr_text_button'),
            onPressed: () {
              final parsed = ReceiptOcrService.parseReceiptText(
                textController.text,
              );
              Navigator.of(ctx).pop();
              _showConfirmOcrResultDialog(context, parsed);
            },
            child: const Text('Phân tích'),
          ),
        ],
      ),
    );
  }

  Future<void> _showConfirmOcrResultDialog(
    BuildContext context,
    ParsedReceiptResult result,
  ) async {
    final dateFmt = DateFormat('dd/MM/yyyy');

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xác nhận thông tin hóa đơn'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tổng / Thành tiền tìm thấy: ${result.amount != null ? CurrencyFormatter.formatVnd(result.amount!) : "Không tìm thấy"}',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Ngày hóa đơn: ${result.date != null ? dateFmt.format(result.date!) : "Giữ nguyên ngày hiện tại"}',
            ),
            const SizedBox(height: AppSpacing.sm),
            Text('Ghi chú gợi ý: ${result.suggestedNote ?? ""}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Hủy'),
          ),
          FilledButton(
            key: const Key('apply_ocr_result_button'),
            onPressed: () {
              setState(() {
                _selectedType = TransactionType.expense;
                _hasInteractedWithAmount = true;
                if (result.amount != null && result.amount! > 0) {
                  _expression = result.amount.toString();
                }
                if (result.date != null) {
                  _selectedDate = result.date!;
                }
                if (result.suggestedNote != null &&
                    result.suggestedNote!.isNotEmpty) {
                  _noteController.text = result.suggestedNote!;
                }
              });
              Navigator.of(ctx).pop();
            },
            child: const Text('Điền sẵn vào form'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleSave(
    BuildContext context,
    List<AccountModel> accounts,
  ) async {
    final amount = _evaluatedAmount;
    final accountId = _selectedAccountId ?? '';
    final toAccountId = _selectedType == TransactionType.transfer
        ? _selectedToAccountId
        : null;
    final categoryId = _selectedType == TransactionType.transfer
        ? null
        : _selectedCategoryId;

    final repo = ref.read(financeRepositoryProvider);

    if (_selectedType == TransactionType.expense ||
        _selectedType == TransactionType.transfer) {
      final sourceAcc = accounts.where((a) => a.id == accountId).firstOrNull;
      if (sourceAcc != null) {
        final existingTransactions = await repo.getActiveTransactions();
        final willNegative = FinanceCalculator.willCauseNegativeBalance(
          account: sourceAcc,
          existingTransactions: existingTransactions,
          spendAmount: amount,
          editingTransactionId: widget.existingTransaction?.id,
        );

        if (willNegative && context.mounted) {
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Cảnh báo số dư ví âm'),
              content: Text(
                'Giao dịch ${CurrencyFormatter.formatVnd(amount)} sẽ làm số dư ví "${sourceAcc.name}" bị âm.\nBạn có muốn tiếp tục lưu giao dịch này không?',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Hủy'),
                ),
                FilledButton(
                  key: const Key('confirm_negative_balance_button'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.warningFor(context),
                  ),
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('Vẫn lưu'),
                ),
              ],
            ),
          );
          if (confirmed != true) return;
        }
      }
    }

    final now = DateTime.now();
    final existing = widget.existingTransaction;
    final noteText = _noteController.text.trim();

    final tx = TransactionModel(
      id: existing?.id ?? const Uuid().v4(),
      type: _selectedType,
      amount: amount,
      accountId: accountId,
      toAccountId: toAccountId,
      categoryId: categoryId,
      transactionDate: _selectedDate,
      note: noteText.isEmpty ? null : noteText,
      recurringRuleId: existing?.recurringRuleId,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );

    await repo.saveTransaction(tx);
    await HapticFeedback.lightImpact();

    final notifService = ref.read(budgetNotificationServiceProvider);
    if (_selectedType == TransactionType.expense) {
      await notifService.checkAndNotifyBudgets(
        repository: repo,
        month: _selectedDate.month,
        year: _selectedDate.year,
      );
    }
    if (existing != null &&
        existing.type == TransactionType.expense &&
        (existing.transactionDate.month != _selectedDate.month ||
            existing.transactionDate.year != _selectedDate.year)) {
      await notifService.checkAndNotifyBudgets(
        repository: repo,
        month: existing.transactionDate.month,
        year: existing.transactionDate.year,
      );
    }
    await ref.read(cloudSyncProvider.notifier).triggerAutoSyncIfEnabled();
    if (context.mounted) {
      Navigator.of(context).pop(true);
    }
  }
}
