import 'package:expense_manager/core/utils/currency_formatter.dart';
import 'package:expense_manager/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Giai đoạn 0 - Kiểm tra định dạng tiền tệ và Khởi tạo UI', () {
    test('CurrencyFormatter định dạng đúng số nguyên sang chuẩn vi_VN (1.500.000 ₫)', () {
      expect(CurrencyFormatter.formatVnd(1500000), '1.500.000 ₫');
      expect(CurrencyFormatter.formatVnd(24850000), '24.850.000 ₫');
      expect(CurrencyFormatter.formatVnd(0), '0 ₫');
    });

    testWidgets(
      'Hiển thị đúng NavigationBar 5 mục và mở được màn Tài khoản/Ví từ Tổng quan',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const ProviderScope(child: ExpenseManagerApp()),
        );
        await tester.pumpAndSettle();

        expect(find.text('Tổng quan'), findsWidgets);
        expect(find.text('Giao dịch'), findsOneWidget);
        expect(find.text('Thêm'), findsOneWidget);
        expect(find.text('Ngân sách'), findsOneWidget);
        expect(find.text('Báo cáo'), findsOneWidget);

        expect(find.text('24.850.000 ₫'), findsOneWidget);

        await tester.tap(find.text('Tài khoản & Ví'));
        await tester.pumpAndSettle();

        expect(find.text('Tài khoản và Ví'), findsOneWidget);
      },
    );
  });
}
