import 'package:flutter/material.dart';

import '../../domain/models/domain_models.dart';
import '../constants/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/currency_formatter.dart';

/// Hiển thị số tiền chuẩn vi_VN với tabularFigures,
/// kèm dấu `+` cho Thu, `-` cho Chi (không chỉ dựa vào màu sắc).
class MoneyText extends StatelessWidget {
  final int amount;
  final TransactionType? type;
  final TextStyle? style;
  final Color? colorOverride;
  final bool showSign;
  final int? maxLines;
  final TextOverflow? overflow;

  const MoneyText({
    super.key,
    required this.amount,
    this.type,
    this.style,
    this.colorOverride,
    this.showSign = true,
    this.maxLines = 1,
    this.overflow = TextOverflow.ellipsis,
  });

  @override
  Widget build(BuildContext context) {
    final Color resolvedColor;
    final String prefix;

    if (type == TransactionType.income) {
      resolvedColor = colorOverride ?? AppColors.incomeFor(context);
      prefix = showSign ? '+' : '';
    } else if (type == TransactionType.expense) {
      resolvedColor = colorOverride ?? AppColors.expenseFor(context);
      prefix = showSign ? '-' : '';
    } else if (type == TransactionType.transfer) {
      resolvedColor = colorOverride ?? AppColors.infoFor(context);
      prefix = '';
    } else {
      resolvedColor = colorOverride ?? Theme.of(context).colorScheme.onSurface;
      prefix = '';
    }

    final baseStyle = AppTheme.tabularStyle(style).copyWith(
      color: resolvedColor,
      fontWeight: style?.fontWeight ?? FontWeight.w700,
    );

    return Text(
      '$prefix${CurrencyFormatter.formatVnd(amount)}',
      style: baseStyle,
      maxLines: maxLines,
      overflow: overflow,
    );
  }
}
