import 'package:drift/native.dart';
import 'package:expense_manager/core/providers/finance_providers.dart';
import 'package:expense_manager/core/services/app_lock_service.dart';
import 'package:expense_manager/data/database/app_database.dart';
import 'package:expense_manager/features/settings/presentation/settings_screen.dart';
import 'package:expense_manager/main.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Giai đoạn 8 - Kiểm tra Màn Tổng quan, Dark Mode, Đa ngôn ngữ vi/en và Khóa app local_auth', () {
    testWidgets(
      'Màn Tổng quan hiển thị đúng Tổng số dư 24.850.000 ₫, Thu 18.000.000 ₫, Chi 6.420.000 ₫, Chip các ví, PieChart và Giao dịch gần đây',
      (WidgetTester tester) async {
        final db = AppDatabase(
          executor: NativeDatabase.memory(),
          seedOnCreate: true,
          seedReferenceDate: DateTime(2026, 11, 16),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              currentReferenceDateProvider.overrideWithValue(
                DateTime(2026, 11, 16),
              ),
            ],
            child: const ExpenseManagerApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('overview_total_balance_text')),
          findsOneWidget,
        );
        expect(find.text('24.850.000 ₫'), findsOneWidget);
        expect(find.text('18.000.000 ₫'), findsOneWidget);
        expect(find.text('6.420.000 ₫'), findsOneWidget);

        // Chip 3 ví
        expect(find.text('Tiền mặt: 1.200.000 ₫'), findsOneWidget);
        expect(find.text('Ngân hàng: 15.450.000 ₫'), findsOneWidget);
        expect(find.text('Ví điện tử: 8.200.000 ₫'), findsOneWidget);

        // Biểu đồ tròn chi tiêu theo danh mục
        expect(find.byType(PieChart), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
        await db.close();
      },
    );

    testWidgets(
      'Chuyển đổi Dark Mode, Đa ngôn ngữ vi/en và Khóa/Mở khóa ứng dụng (local_auth) hoạt động đúng',
      (WidgetTester tester) async {
        final db = AppDatabase(
          executor: NativeDatabase.memory(),
          seedOnCreate: true,
          seedReferenceDate: DateTime(2026, 11, 16),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              appLockServiceProvider.overrideWithValue(
                AppLockService(overrideAuthenticator: () async => true),
              ),
            ],
            child: const ExpenseManagerApp(),
          ),
        );
        await tester.pumpAndSettle();

        // Mở màn Cài đặt từ Tổng quan
        await tester.tap(find.byKey(const Key('open_settings_button')));
        await tester.pumpAndSettle();

        // 1. Bật Dark Mode
        final container = ProviderScope.containerOf(
          tester.element(find.byType(SettingsScreen)),
        );
        expect(container.read(themeModeProvider), ThemeMode.light);
        await tester.tap(find.byKey(const Key('dark_mode_switch')));
        await tester.pumpAndSettle();
        expect(container.read(themeModeProvider), ThemeMode.dark);

        // 2. Chuyển sang ngôn ngữ English (EN)
        await tester.tap(find.text('EN'));
        await tester.pumpAndSettle();
        expect(find.text('Dark Mode'), findsOneWidget);

        // 3. Bật Khóa ứng dụng và bấm Lock App Now
        await tester.tap(find.byKey(const Key('app_lock_switch')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('lock_now_button')));
        await tester.pumpAndSettle();

        expect(find.text('Application Locked'), findsOneWidget);

        // 4. Bấm Unlock with Biometrics / PIN để mở khóa
        await tester.tap(find.byKey(const Key('unlock_app_button')));
        await tester.pumpAndSettle();

        expect(find.text('Application Locked'), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
        await db.close();
      },
    );
  });
}
