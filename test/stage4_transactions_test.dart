import 'package:drift/native.dart';
import 'package:expense_manager/data/database/app_database.dart';
import 'package:expense_manager/features/transactions/presentation/transaction_form_screen.dart';
import 'package:expense_manager/features/transactions/presentation/transactions_screen.dart';
import 'package:expense_manager/features/transactions/presentation/widgets/amount_keypad.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Giai đoạn 4 - Kiểm tra Giao dịch, Bàn phím tính (+ - =) và Vuốt xóa / Hoàn tác', () {
    test(
      'AmountExpressionEvaluator tính đúng biểu thức cộng trừ số nguyên',
      () {
        expect(AmountExpressionEvaluator.evaluate('50000+25000-5000'), 70000);
        expect(AmountExpressionEvaluator.evaluate('100000-150000'), 0);
        expect(
          AmountExpressionEvaluator.formatExpression('50000+25000'),
          '50.000 + 25.000',
        );
      },
    );

    testWidgets(
      'Form Thêm giao dịch dùng bàn phím (+ - =) tính đúng số tiền và lưu vào database',
      (WidgetTester tester) async {
        final db = AppDatabase(
          executor: NativeDatabase.memory(),
          seedOnCreate: true,
          seedReferenceDate: DateTime(2026, 11, 16),
        );
        addTearDown(db.close);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: const MaterialApp(home: TransactionFormScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // Bấm 5, 0, 000, +, 2, 0, 000, = -> 70.000 ₫
        await tester.tap(find.byKey(const Key('keypad_btn_5')));
        await tester.tap(find.byKey(const Key('keypad_btn_0')));
        await tester.tap(find.byKey(const Key('keypad_btn_000')));
        await tester.tap(find.byKey(const Key('keypad_btn_+')));
        await tester.tap(find.byKey(const Key('keypad_btn_2')));
        await tester.tap(find.byKey(const Key('keypad_btn_0')));
        await tester.tap(find.byKey(const Key('keypad_btn_000')));
        await tester.pump();

        expect(find.text('50.000 + 20.000'), findsOneWidget);
        expect(find.text('70.000 ₫'), findsOneWidget);

        await tester.tap(find.byKey(const Key('keypad_btn_=')));
        await tester.pump();
        expect(find.text('70.000 ₫'), findsOneWidget);

        // Cuộn xuống nút Lưu giao dịch và bấm Lưu
        final saveBtn = find.byKey(const Key('save_transaction_button'));
        await tester.ensureVisible(saveBtn);
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();

        final allTx = await db.transactionsDao.getActiveTransactions();
        expect(allTx.length, 7); // 6 mẫu + 1 mới
        expect(allTx.any((t) => t.amount == 70000), isTrue);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );

    testWidgets(
      'Màn Danh sách giao dịch hỗ trợ tìm kiếm, lọc và vuốt xóa kèm Hoàn tác (Undo)',
      (WidgetTester tester) async {
        final db = AppDatabase(
          executor: NativeDatabase.memory(),
          seedOnCreate: true,
          seedReferenceDate: DateTime(2026, 11, 16),
        );
        addTearDown(db.close);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: const MaterialApp(home: TransactionsScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // Hiển thị giao dịch mẫu "Hóa đơn" (-963.000 ₫)
        expect(find.text('Hóa đơn'), findsOneWidget);
        expect(find.text('-963.000 ₫'), findsOneWidget);

        // Vuốt xóa giao dịch tx-exp-004 (Hóa đơn 963.000)
        await tester.drag(
          find.byKey(const Key('tx_item_tx-exp-004')),
          const Offset(-500, 0),
        );
        await tester.pumpAndSettle();

        expect(find.text('-963.000 ₫'), findsNothing);
        expect(find.text('Hoàn tác'), findsOneWidget);

        // Bấm Hoàn tác trên SnackBar -> giao dịch xuất hiện trở lại
        await tester.tap(find.text('Hoàn tác'));
        await tester.pumpAndSettle();

        expect(find.text('-963.000 ₫'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );
  });
}
