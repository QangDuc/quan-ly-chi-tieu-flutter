import 'package:intl/intl.dart';

class CurrencyFormatter {
  CurrencyFormatter._();

  static final NumberFormat _vndFormat = NumberFormat.currency(
    locale: 'vi_VN',
    symbol: '₫',
    decimalDigits: 0,
  );

  static final NumberFormat _numberOnlyFormat = NumberFormat.decimalPattern(
    'vi_VN',
  );

  /// Định dạng số nguyên (đồng) sang chuỗi tiền tệ chuẩn: `1.500.000 ₫`
  static String formatVnd(int amount) {
    final formatted = _vndFormat
        .format(amount)
        .replaceAll('\u00A0', ' ')
        .trim();
    return formatted;
  }

  /// Định dạng chỉ lấy phần số có dấu chấm phân cách: `1.500.000`
  static String formatNumber(int amount) {
    return _numberOnlyFormat.format(amount);
  }
}
