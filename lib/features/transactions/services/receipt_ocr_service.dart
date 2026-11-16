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

  /// Regex tìm dòng chứa từ khóa Tổng / Thành tiền / Thanh toán / Total
  static final RegExp _totalKeywordRegex = RegExp(
    r'(tổng\s*cộng|tổng\s*tiền|tổng\s*thanh\s*toán|thành\s*tiền|thanh\s*toán|tong\s*cong|thanh\s*tien|tổng|tong|total)',
    caseSensitive: false,
    unicode: true,
  );

  /// Regex bắt các chuỗi số tiền trên hóa đơn (ví dụ: 256.800, 1,250,000, 150000)
  static final RegExp _amountNumberRegex = RegExp(
    r'(\d{1,3}(?:[.,]\d{3})+|\d{4,12})',
  );

  /// Regex bắt ngày dd/MM/yyyy hoặc dd-MM-yyyy
  static final RegExp _dateRegex = RegExp(
    r'\b(0?[1-9]|[12]\d|3[01])[\/\-](0?[1-9]|1[0-2])[\/\-](20\d{2})\b',
  );

  static int? _parseVndNumber(String rawNumber) {
    final digitsOnly = rawNumber.replaceAll(RegExp(r'[^\d]'), '');
    if (digitsOnly.isEmpty) return null;
    final val = int.tryParse(digitsOnly);
    if (val == null || val <= 0) return null;
    return val;
  }

  /// Hàm thuần phân tích văn bản OCR từ hóa đơn để trích xuất số tiền ("Tổng/Thành tiền"), ngày và ghi chú.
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

    // 2. Ưu tiên tìm dòng có từ khóa "Tổng / Thành tiền / Tổng cộng / Thanh toán"
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (_totalKeywordRegex.hasMatch(line)) {
        final matches = _amountNumberRegex.allMatches(line).toList();
        if (matches.isNotEmpty) {
          extractedAmount = _parseVndNumber(matches.last.group(0)!);
          if (extractedAmount != null) break;
        }
        // Trường hợp số tiền nằm ở dòng ngay kế tiếp dưới chữ "Tổng cộng"
        if (i + 1 < lines.length) {
          final nextLineMatches = _amountNumberRegex
              .allMatches(lines[i + 1])
              .toList();
          if (nextLineMatches.isNotEmpty) {
            extractedAmount = _parseVndNumber(nextLineMatches.last.group(0)!);
            if (extractedAmount != null) break;
          }
        }
      }
    }

    // 3. Nếu không có từ khóa "Tổng/Thành tiền", lấy số tiền lớn nhất hợp lệ trên hóa đơn
    if (extractedAmount == null) {
      var maxFound = 0;
      for (final line in lines) {
        for (final m in _amountNumberRegex.allMatches(line)) {
          final val = _parseVndNumber(m.group(0)!);
          if (val != null && val > maxFound && val <= 999999999) {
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
