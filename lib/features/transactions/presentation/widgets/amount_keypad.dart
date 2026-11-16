import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';

/// Bộ tính biểu thức số nguyên thuần cho bàn phím nhập tiền (+, -, =).
class AmountExpressionEvaluator {
  AmountExpressionEvaluator._();

  /// Tính kết quả biểu thức chỉ gồm các số nguyên và toán tử `+`, `-`.
  /// Ví dụ: `"50000+25000-5000"` -> `70000`.
  static int evaluate(String expression) {
    final cleaned = expression.replaceAll(' ', '').replaceAll('.', '');
    if (cleaned.isEmpty) return 0;

    var total = 0;
    var currentNumberStr = '';
    var currentSign = 1;

    for (var i = 0; i < cleaned.length; i++) {
      final ch = cleaned[i];
      if (ch == '+' || ch == '-') {
        if (currentNumberStr.isNotEmpty) {
          final val = int.tryParse(currentNumberStr) ?? 0;
          total += currentSign * val;
          currentNumberStr = '';
        }
        currentSign = (ch == '+') ? 1 : -1;
      } else if (RegExp(r'\d').hasMatch(ch)) {
        currentNumberStr += ch;
      }
    }

    if (currentNumberStr.isNotEmpty) {
      final val = int.tryParse(currentNumberStr) ?? 0;
      total += currentSign * val;
    }

    return total < 0 ? 0 : total;
  }

  /// Định dạng biểu thức có dấu chấm phân cách hàng nghìn cho từng toán hạng.
  static String formatExpression(String rawExpression) {
    if (rawExpression.isEmpty) return '0';
    final buffer = StringBuffer();
    var currentDigits = '';

    void flushDigits() {
      if (currentDigits.isNotEmpty) {
        final val = int.tryParse(currentDigits) ?? 0;
        buffer.write(CurrencyFormatter.formatNumber(val));
        currentDigits = '';
      }
    }

    for (var i = 0; i < rawExpression.length; i++) {
      final ch = rawExpression[i];
      if (ch == '+' || ch == '-') {
        flushDigits();
        buffer.write(' $ch ');
      } else if (RegExp(r'\d').hasMatch(ch)) {
        currentDigits += ch;
      }
    }
    flushDigits();
    return buffer.toString();
  }
}

class AmountKeypad extends StatelessWidget {
  final String expression;
  final ValueChanged<String> onExpressionChanged;

  const AmountKeypad({
    super.key,
    required this.expression,
    required this.onExpressionChanged,
  });

  void _onKeyTap(BuildContext context, String key) {
    // Tự tắt bàn phím hệ thống khi người dùng bấm bàn phím tự tạo
    FocusScope.of(context).unfocus();
    var exp = expression;

    if (key == 'C') {
      onExpressionChanged('');
      return;
    }

    if (key == '⌫') {
      if (exp.isNotEmpty) {
        onExpressionChanged(exp.substring(0, exp.length - 1));
      }
      return;
    }

    if (key == '=') {
      final result = AmountExpressionEvaluator.evaluate(exp);
      onExpressionChanged(result > 0 ? result.toString() : '');
      return;
    }

    if (key == '+' || key == '-') {
      if (exp.isEmpty) return;
      final lastChar = exp[exp.length - 1];
      if (lastChar == '+' || lastChar == '-') {
        onExpressionChanged('${exp.substring(0, exp.length - 1)}$key');
      } else {
        onExpressionChanged('$exp$key');
      }
      return;
    }

    if (exp == '0') {
      exp = '';
    }
    if (exp.isEmpty && (key == '0' || key == '000')) {
      return;
    }
    final parts = exp.split(RegExp(r'[+\-]'));
    final lastPart = parts.isNotEmpty ? parts.last : '';
    if (lastPart.length + key.length > 12) {
      return;
    }

    onExpressionChanged('$exp$key');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rows = [
      ['7', '8', '9', '⌫'],
      ['4', '5', '6', '+'],
      ['1', '2', '3', '-'],
      ['C', '0', '000', '='],
    ];

    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        border: Border.all(
          color: theme.colorScheme.outline.withValues(alpha: 0.65),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: rows.map((row) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
            child: Row(
              children: row.map((label) {
                final isOperator = label == '+' || label == '-' || label == '=';
                final isAction = label == 'C' || label == '⌫';

                Color? bgColor;
                Color? fgColor;
                if (label == '=') {
                  bgColor = AppColors.primary;
                  fgColor = AppColors.onPrimary;
                } else if (isOperator) {
                  bgColor = theme.colorScheme.primary.withValues(alpha: 0.14);
                  fgColor = theme.colorScheme.primary;
                } else if (isAction) {
                  bgColor = AppColors.expenseFor(context)
                      .withValues(alpha: 0.14);
                  fgColor = AppColors.expenseFor(context);
                }

                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xxs,
                    ),
                    child: SizedBox(
                      height: AppSpacing.minTouchTarget,
                      child: FilledButton.tonal(
                        key: Key('keypad_btn_$label'),
                        style: FilledButton.styleFrom(
                          backgroundColor: bgColor,
                          foregroundColor: fgColor,
                          minimumSize: const Size(0, AppSpacing.minTouchTarget),
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              AppSpacing.inputRadius,
                            ),
                          ),
                        ),
                        onPressed: () => _onKeyTap(context, label),
                        child: Text(
                          label,
                          style: AppTheme.tabularStyle(
                            theme.textTheme.titleMedium,
                          ).copyWith(fontSize: 18, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          );
        }).toList(),
      ),
    );
  }
}
