import 'package:drift/native.dart';
import 'package:expense_manager/data/database/app_database.dart';
import 'package:expense_manager/features/accounts/presentation/accounts_screen.dart';
import 'package:expense_manager/features/categories/presentation/categories_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Giai đoạn 3 - Kiểm tra màn Tài khoản/Ví và Danh mục', () {
    testWidgets(
      'Màn Tài khoản và Ví hiển thị đúng tổng tài sản 24.850.000 ₫, 3 ví mẫu và chuyển tiền giữa ví',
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
            child: const MaterialApp(home: AccountsScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Tổng tài sản'), findsOneWidget);
        expect(find.text('24.850.000 ₫'), findsOneWidget);
        expect(find.text('Tiền mặt'), findsWidgets);
        expect(find.text('1.200.000 ₫'), findsOneWidget);
        expect(find.text('15.450.000 ₫'), findsOneWidget);
        expect(find.text('8.200.000 ₫'), findsOneWidget);

        // Mở hộp thoại Chuyển tiền (mặc định từ Tiền mặt sang Ngân hàng)
        await tester.tap(find.text('Chuyển tiền'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('transfer_amount_input')),
          '200000',
        );
        await tester.tap(find.byKey(const Key('submit_transfer_button')));
        await tester.pumpAndSettle();

        // Số dư Tiền mặt giảm còn 1.000.000 ₫, Ngân hàng tăng lên 15.650.000 ₫, Tổng tài sản vẫn 24.850.000 ₫
        expect(find.text('1.000.000 ₫'), findsOneWidget);
        expect(find.text('15.650.000 ₫'), findsOneWidget);
        expect(find.text('24.850.000 ₫'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );

    testWidgets(
      'Màn Danh mục Thu / Chi tách biệt 2 tab riêng và cho phép thêm danh mục mới',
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
            child: const MaterialApp(home: CategoriesScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // Tab Danh mục Chi hiển thị Ăn uống, Di chuyển...
        expect(find.text('Ăn uống'), findsOneWidget);
        expect(find.text('Di chuyển'), findsOneWidget);

        // Chuyển sang Tab Danh mục Thu
        await tester.tap(find.text('Danh mục Thu'));
        await tester.pumpAndSettle();
        expect(find.text('Lương'), findsOneWidget);
        expect(find.text('Thưởng'), findsOneWidget);

        // Thêm danh mục Thu mới
        await tester.tap(find.byKey(const Key('add_category_fab')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('category_name_input')),
          'Cổ tức',
        );
        await tester.tap(find.byKey(const Key('save_category_button')));
        await tester.pumpAndSettle();

        expect(find.text('Cổ tức'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );
  });
}
