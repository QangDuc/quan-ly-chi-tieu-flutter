import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

class ParsedReceiptResult {
  final String rawText;
  final int? amount;
  final DateTime? date;
  final String? suggestedNote;

  const ParsedReceiptResult({
    required this.rawText,
    this.amount,
    this.date,
    this.suggestedNote,
  });
}

class ReceiptOcrService {
  ReceiptOcrService._();

  /// Regex ưu tiên cao nhất: "tổng cộng", "tổng thanh toán", "thành tiền", "grand total", "total"
  static final RegExp _primaryTotalKeywordRegex = RegExp(
    r'(tổng\s*cộng|tổng\s*thanh\s*toán|thành\s*tiền|tong\s*cong|tong\s*thanh\s*toan|thanh\s*tien|grand\s*total|\btotal\b|tổng\s*tiền|thanh\s*toán|tổng|tong)',
    caseSensitive: false,
    unicode: true,
  );

  /// Regex bắt các chuỗi số trên hóa đơn (ví dụ: 256.800, 1,250,000, 150000)
  static final RegExp _amountNumberRegex = RegExp(
    r'(\d{1,3}(?:[.,]\d{3})+|\d{4,15})',
  );

  /// Regex bắt ngày dd/MM/yyyy hoặc dd-MM-yyyy
  static final RegExp _dateRegex = RegExp(
    r'\b(0?[1-9]|[12]\d|3[01])[\/\-](0?[1-9]|1[0-2])[\/\-](20\d{2})\b',
  );

  static int? _parseVndNumber(String rawNumber, {bool isFallback = false}) {
    final digitsOnly = rawNumber.replaceAll(RegExp(r'[^\d]'), '');
    if (digitsOnly.isEmpty) return null;

    if (isFallback) {
      // Nhánh dự phòng: bỏ qua số bắt đầu bằng 0 (SĐT, MST) hoặc có từ 10 chữ số trở lên
      if (digitsOnly.startsWith('0') || digitsOnly.length >= 10) {
        return null;
      }
    }

    final val = int.tryParse(digitsOnly);
    if (val == null || val <= 0) return null;
    return val;
  }

  /// Hàm thuần phân tích văn bản OCR từ hóa đơn để trích xuất số tiền, ngày và ghi chú.
  /// Ưu tiên dòng "tổng cộng / tổng thanh toán / total" và lấy dòng khớp CUỐI CÙNG.
  /// Nhánh dự phòng bỏ qua số bắt đầu bằng 0 hoặc có từ 10 chữ số trở lên.
  static ParsedReceiptResult parseReceiptText(String rawText) {
    final lines = rawText
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    int? extractedAmount;
    DateTime? extractedDate;
    String? merchantNote;

    if (lines.isNotEmpty) {
      merchantNote = 'Hóa đơn: ${lines.first}';
    }

    // 1. Tìm ngày trên hóa đơn
    for (final line in lines) {
      final dateMatch = _dateRegex.firstMatch(line);
      if (dateMatch != null) {
        final d = int.tryParse(dateMatch.group(1)!);
        final m = int.tryParse(dateMatch.group(2)!);
        final y = int.tryParse(dateMatch.group(3)!);
        if (d != null && m != null && y != null) {
          extractedDate = DateTime(y, m, d);
          break;
        }
      }
    }

    // 2. Ưu tiên tìm dòng có từ khóa "Tổng cộng / Tổng thanh toán / Thành tiền / Total"
    // Duyệt toàn bộ và lấy kết quả của dòng khớp CUỐI CÙNG trên hóa đơn
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (_primaryTotalKeywordRegex.hasMatch(line)) {
        final matches = _amountNumberRegex.allMatches(line).toList();
        if (matches.isNotEmpty) {
          final candidate = _parseVndNumber(matches.last.group(0)!);
          if (candidate != null) {
            extractedAmount = candidate;
            continue;
          }
        }
        // Trường hợp số tiền nằm ở dòng ngay kế tiếp dưới chữ "TỔNG CỘNG" / "THÀNH TIỀN"
        if (i + 1 < lines.length) {
          final nextLineMatches = _amountNumberRegex
              .allMatches(lines[i + 1])
              .toList();
          if (nextLineMatches.isNotEmpty) {
            final candidate = _parseVndNumber(nextLineMatches.last.group(0)!);
            if (candidate != null) {
              extractedAmount = candidate;
            }
          }
        }
      }
    }

    // 3. Nhánh dự phòng: bỏ qua các dòng có ngày tháng, bỏ qua số bắt đầu bằng 0 hoặc >= 10 chữ số
    if (extractedAmount == null) {
      var maxFound = 0;
      for (final line in lines) {
        // Loại bỏ phần chuỗi ngày tháng khỏi dòng trước khi tìm số tiền dự phòng
        final lineWithoutDates = line.replaceAll(_dateRegex, '');
        for (final m in _amountNumberRegex.allMatches(lineWithoutDates)) {
          final val = _parseVndNumber(m.group(0)!, isFallback: true);
          if (val != null && val > maxFound) {
            maxFound = val;
          }
        }
      }
      if (maxFound > 0) {
        extractedAmount = maxFound;
      }
    }

    return ParsedReceiptResult(
      rawText: rawText,
      amount: extractedAmount,
      date: extractedDate,
      suggestedNote: merchantNote,
    );
  }

  /// Chụp hoặc chọn ảnh hóa đơn và nhận diện văn bản bằng Google ML Kit Text Recognition.
  static Future<ParsedReceiptResult?> scanFromImageSource(
    ImageSource source,
  ) async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: source, imageQuality: 85);
    if (pickedFile == null) {
      return null;
    }

    final inputImage = InputImage.fromFilePath(pickedFile.path);
    final textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final recognizedText = await textRecognizer.processImage(inputImage);
      return parseReceiptText(recognizedText.text);
    } finally {
      await textRecognizer.close();
    }
  }
}
