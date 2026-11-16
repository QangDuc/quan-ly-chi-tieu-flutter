import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/providers/finance_providers.dart';
import '../../../core/services/budget_notification_service.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/repositories/drift_finance_repository.dart';
import '../../../domain/models/domain_models.dart';
import '../../../domain/services/finance_calculator.dart';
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
  String? _errorText;
  bool _showKeypad = true;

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
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  int get _evaluatedAmount => AmountExpressionEvaluator.evaluate(_expression);

  Color get _typeColor {
    switch (_selectedType) {
      case TransactionType.expense:
        return AppColors.expense;
      case TransactionType.income:
        return AppColors.income;
      case TransactionType.transfer:
        return AppColors.info;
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

    final isEditing = widget.existingTransaction != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Sửa giao dịch' : 'Thêm giao dịch'),
        actions: [
          TextButton.icon(
            key: const Key('scan_receipt_button'),
            onPressed: () => _showOcrSourceSheet(context),
            icon: const Icon(Icons.document_scanner_outlined),
            label: const Text('Quét hóa đơn'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 1. Chọn loại giao dịch: Chi / Thu / Chuyển khoản
          SegmentedButton<TransactionType>(
            segments: const [
              ButtonSegment(
                value: TransactionType.expense,
                label: Text('Chi tiêu'),
                icon: Icon(Icons.arrow_upward),
              ),
              ButtonSegment(
                value: TransactionType.income,
                label: Text('Thu nhập'),
                icon: Icon(Icons.arrow_downward),
              ),
              ButtonSegment(
                value: TransactionType.transfer,
                label: Text('Chuyển khoản'),
                icon: Icon(Icons.swap_horiz),
              ),
            ],
            selected: {_selectedType},
            onSelectionChanged: (selection) {
              setState(() {
                _selectedType = selection.first;
                _errorText = null;
              });
            },
          ),
          const SizedBox(height: 16),

          // 2. Khung hiển thị Số tiền và Biểu thức đang tính
          InkWell(
            onTap: () => setState(() => _showKeypad = !_showKeypad),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _typeColor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _typeColor.withValues(alpha: 0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Số tiền (${_selectedType.label})',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _typeColor,
                        ),
                      ),
                      Icon(
                        _showKeypad
                            ? Icons.keyboard_hide_outlined
                            : Icons.calculate_outlined,
                        size: 20,
                        color: _typeColor,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (_expression.contains('+') || _expression.contains('-'))
                    Text(
                      AmountExpressionEvaluator.formatExpression(_expression),
                      key: const Key('expression_display_text'),
                      style: const TextStyle(
                        fontSize: 15,
                        color: AppColors.textSecondaryLight,
                      ),
                    ),
                  Text(
                    CurrencyFormatter.formatVnd(_evaluatedAmount),
                    key: const Key('evaluated_amount_text'),
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: _typeColor,
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (_showKeypad) ...[
            const SizedBox(height: 12),
            AmountKeypad(
              expression: _expression,
              onExpressionChanged: (newExp) {
                setState(() {
                  _expression = newExp;
                  _errorText = null;
                });
              },
            ),
          ],

          const SizedBox(height: 16),

          // 3. Chọn Ví nguồn (và Ví đích nếu là Chuyển khoản)
          if (accounts.isNotEmpty)
            DropdownButtonFormField<String>(
              key: ValueKey('source_acc_$_selectedAccountId'),
              initialValue: _selectedAccountId,
              decoration: InputDecoration(
                labelText: _selectedType == TransactionType.transfer
                    ? 'Từ ví (Ví nguồn)'
                    : 'Ví giao dịch',
                border: const OutlineInputBorder(),
              ),
              items: accounts
                  .map(
                    (a) => DropdownMenuItem(value: a.id, child: Text(a.name)),
                  )
                  .toList(),
              onChanged: (val) {
                setState(() {
                  _selectedAccountId = val;
                  _errorText = null;
                });
              },
            ),

          if (_selectedType == TransactionType.transfer &&
              accounts.isNotEmpty) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey('dest_acc_$_selectedToAccountId'),
              initialValue: _selectedToAccountId,
              decoration: const InputDecoration(
                labelText: 'Đến ví (Ví đích)',
                border: OutlineInputBorder(),
              ),
              items: accounts
                  .map(
                    (a) => DropdownMenuItem(value: a.id, child: Text(a.name)),
                  )
                  .toList(),
              onChanged: (val) {
                setState(() {
                  _selectedToAccountId = val;
                  _errorText = null;
                });
              },
            ),
          ],

          // 4. Chọn Danh mục (chỉ hiện khi là Chi hoặc Thu)
          if (_selectedType != TransactionType.transfer) ...[
            const SizedBox(height: 16),
            Text(
              _selectedType == TransactionType.expense
                  ? 'Danh mục Chi tiêu'
                  : 'Danh mục Thu nhập',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: filteredCategories.map((cat) {
                final isSelected = cat.id == _selectedCategoryId;
                return ChoiceChip(
                  key: Key('cat_chip_${cat.id}'),
                  label: Text(cat.name),
                  selected: isSelected,
                  onSelected: (_) {
                    setState(() {
                      _selectedCategoryId = cat.id;
                      _errorText = null;
                    });
                  },
                );
              }).toList(),
            ),
          ],

          const SizedBox(height: 16),

          // 5. Chọn Ngày giao dịch
          Card(
            child: ListTile(
              leading: const Icon(Icons.calendar_today_outlined),
              title: const Text('Ngày giao dịch'),
              subtitle: Text(DateFormat('dd/MM/yyyy').format(_selectedDate)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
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
            decoration: const InputDecoration(
              labelText: 'Ghi chú',
              hintText: 'Nhập nội dung giao dịch...',
              border: OutlineInputBorder(),
            ),
          ),

          if (_errorText != null) ...[
            const SizedBox(height: 12),
            Text(
              _errorText!,
              style: const TextStyle(
                color: AppColors.expense,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],

          const SizedBox(height: 20),

          FilledButton.icon(
            key: const Key('save_transaction_button'),
            onPressed: () => _handleSave(context, accounts),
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
            border: OutlineInputBorder(),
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
            const SizedBox(height: 8),
            Text(
              'Ngày hóa đơn: ${result.date != null ? dateFmt.format(result.date!) : "Giữ nguyên ngày hiện tại"}',
            ),
            const SizedBox(height: 8),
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

    final validationError = FinanceCalculator.validateTransaction(
      type: _selectedType,
      amount: amount,
      accountId: accountId,
      toAccountId: toAccountId,
      categoryId: categoryId,
      transactionDate: _selectedDate,
    );

    if (validationError != null) {
      setState(() => _errorText = validationError);
      return;
    }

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
                    backgroundColor: AppColors.warning,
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
    if (_selectedType == TransactionType.expense) {
      await ref
          .read(budgetNotificationServiceProvider)
          .checkAndNotifyBudgets(
            repository: repo,
            month: _selectedDate.month,
            year: _selectedDate.year,
          );
    }
    if (context.mounted) {
      Navigator.of(context).pop(true);
    }
  }
}
