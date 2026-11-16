import 'dart:io';

import 'package:csv/csv.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../domain/models/domain_models.dart';
import '../../../domain/services/finance_calculator.dart';

class ReportExportService {
  ReportExportService._();

  /// Tạo nội dung chuỗi CSV (kèm BOM UTF-8 \uFEFF cho Excel) cho danh sách giao dịch trong khoảng thời gian báo cáo.
  static String generateCsvContent({
    required List<TransactionModel> transactions,
    required Map<String, AccountModel> accountMap,
    required Map<String, CategoryModel> categoryMap,
    required DateTime startDate,
    required DateTime endDate,
  }) {
    final summary = FinanceCalculator.calculateRangeSummary(
      transactions: transactions,
      startDate: startDate,
      endDate: endDate,
    );
    final filtered = FinanceCalculator.filterTransactionsByRange(
      transactions: transactions,
      startDate: startDate,
      endDate: endDate,
    );

    final dateFmt = DateFormat('dd/MM/yyyy');
    final rows = <List<dynamic>>[
      [
        'BAO CAO CHI TIEU CA NHAN',
        '${dateFmt.format(startDate)} - ${dateFmt.format(endDate)}',
      ],
      ['Tong thu (VND)', summary.totalIncome],
      ['Tong chi (VND)', summary.totalExpense],
      ['Tiet kiem rong (VND)', summary.savingsRate.netSavings],
      ['Ty le tiet kiem', summary.savingsRate.displayText],
      [],
      ['Ngay', 'Loai', 'Danh muc', 'Vi', 'So tien (VND)', 'Ghi chu'],
      ...filtered.map((tx) {
        final accName = accountMap[tx.accountId]?.name ?? tx.accountId;
        final catName = tx.type == TransactionType.transfer
            ? 'Chuyển khoản'
            : (categoryMap[tx.categoryId]?.name ?? '');
        return [
          dateFmt.format(tx.transactionDate),
          tx.type.label,
          catName,
          accName,
          tx.amount,
          tx.note ?? '',
        ];
      }),
    ];

    final encoded = csv.encode(rows);
    return encoded.startsWith('\uFEFF') ? encoded : '\uFEFF$encoded';
  }

  /// Xuất file CSV và mở hộp thoại chia sẻ của hệ điều hành.
  static Future<File> exportAndShareCsv({
    required List<TransactionModel> transactions,
    required Map<String, AccountModel> accountMap,
    required Map<String, CategoryModel> categoryMap,
    required DateTime startDate,
    required DateTime endDate,
    Directory? directoryOverride,
    bool shareFile = true,
  }) async {
    final content = generateCsvContent(
      transactions: transactions,
      accountMap: accountMap,
      categoryMap: categoryMap,
      startDate: startDate,
      endDate: endDate,
    );
    final dir = directoryOverride ?? await getTemporaryDirectory();
    final file = File(p.join(dir.path, 'bao_cao_chi_tieu.csv'));
    await file.writeAsString(content);

    if (shareFile) {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text: 'Báo cáo chi tiêu cá nhân (CSV)',
        ),
      );
    }
    return file;
  }
}
