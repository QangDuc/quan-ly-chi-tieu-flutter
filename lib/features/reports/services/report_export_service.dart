import 'dart:io';
import 'dart:typed_data';

import 'package:csv/csv.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../../core/utils/currency_formatter.dart';
import '../../../domain/models/domain_models.dart';
import '../../../domain/services/finance_calculator.dart';

class ReportExportService {
  ReportExportService._();

  /// Tạo nội dung chuỗi CSV cho danh sách giao dịch trong khoảng thời gian báo cáo.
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

  /// Tạo dữ liệu PDF (`Uint8List`) cho báo cáo chi tiêu.
  static Future<Uint8List> generatePdfBytes({
    required List<TransactionModel> transactions,
    required Map<String, AccountModel> accountMap,
    required Map<String, CategoryModel> categoryMap,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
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

    final doc = pw.Document();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (context) => [
          pw.Text(
            'BAO CAO TAI CHINH CA NHAN',
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            'Ky bao cao: ${dateFmt.format(startDate)} - ${dateFmt.format(endDate)}',
          ),
          pw.SizedBox(height: 16),
          pw.TableHelper.fromTextArray(
            headers: const ['Chi tieu tong hop', 'Gia tri'],
            data: [
              [
                'Tong thu',
                '${CurrencyFormatter.formatNumber(summary.totalIncome)} VND',
              ],
              [
                'Tong chi',
                '${CurrencyFormatter.formatNumber(summary.totalExpense)} VND',
              ],
              [
                'Tiet kiem rong',
                '${CurrencyFormatter.formatNumber(summary.savingsRate.netSavings)} VND',
              ],
              ['Ty le tiet kiem', summary.savingsRate.displayText],
            ],
          ),
          pw.SizedBox(height: 20),
          pw.Text(
            'Chi tiet giao dich (${filtered.length})',
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          pw.TableHelper.fromTextArray(
            headers: const ['Ngay', 'Loai', 'So tien (VND)', 'Ghi chu'],
            data: filtered.map((tx) {
              return [
                dateFmt.format(tx.transactionDate),
                tx.type.value.toUpperCase(),
                CurrencyFormatter.formatNumber(tx.amount),
                tx.note ?? '',
              ];
            }).toList(),
          ),
        ],
      ),
    );

    return doc.save();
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

  /// Xuất file PDF và mở hộp thoại chia sẻ của hệ điều hành.
  static Future<File> exportAndSharePdf({
    required List<TransactionModel> transactions,
    required Map<String, AccountModel> accountMap,
    required Map<String, CategoryModel> categoryMap,
    required DateTime startDate,
    required DateTime endDate,
    Directory? directoryOverride,
    bool shareFile = true,
  }) async {
    final bytes = await generatePdfBytes(
      transactions: transactions,
      accountMap: accountMap,
      categoryMap: categoryMap,
      startDate: startDate,
      endDate: endDate,
    );
    final dir = directoryOverride ?? await getTemporaryDirectory();
    final file = File(p.join(dir.path, 'bao_cao_chi_tieu.pdf'));
    await file.writeAsBytes(bytes);

    if (shareFile) {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text: 'Báo cáo chi tiêu cá nhân (PDF)',
        ),
      );
    }
    return file;
  }
}
