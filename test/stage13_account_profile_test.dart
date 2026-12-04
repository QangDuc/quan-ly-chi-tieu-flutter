import 'dart:io';

import 'package:drift/native.dart';
import 'package:expense_manager/core/constants/app_colors.dart';
import 'package:expense_manager/core/services/app_settings_storage_service.dart';
import 'package:expense_manager/core/theme/app_theme.dart';
import 'package:expense_manager/data/database/app_database.dart';
import 'package:expense_manager/data/database/seed_data.dart';
import 'package:expense_manager/data/repositories/drift_finance_repository.dart';
import 'package:expense_manager/domain/services/finance_calculator.dart';
import 'package:expense_manager/features/cloud_sync/services/supabase_sync_service.dart';
import 'package:expense_manager/features/settings/presentation/account_profile_screen.dart';
import 'package:expense_manager/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Giai đoạn 13 - Quản lý Tài khoản Cá nhân trong Cài đặt', () {
    test('1. AppSettingsStorageService lưu & đọc bền vững Tên hiển thị, Mục tiêu tài chính và Màu Avatar', () async {
      final tempDir = await Directory.systemTemp.createTemp('em_profile_');
      try {
        const settings = PersistedAppSettings(
          profileDisplayName: 'Quang Đức',
          profileBio: 'Tiết kiệm 30% thu nhập mỗi tháng',
          profileAvatarColor: 0xFF1D4ED8,
        );
        await AppSettingsStorageService.save(
          settings,
          directoryOverride: () async => tempDir,
        );
        final loaded = await AppSettingsStorageService.load(
          directoryOverride: () async => tempDir,
        );
        expect(loaded.profileDisplayName, 'Quang Đức');
        expect(loaded.profileBio, 'Tiết kiệm 30% thu nhập mỗi tháng');
        expect(loaded.profileAvatarColor, 0xFF1D4ED8);
      } finally {
        await tempDir.delete(recursive: true);
      }
    });

    test('2. InMemorySupabaseRemoteGateway hỗ trợ Đổi mật khẩu và Quên mật khẩu đúng nghiệp vụ', () async {
      final store = InMemorySupabaseStore();
      final gateway = InMemorySupabaseRemoteGateway(store);

      final session = await gateway.signUp(
        email: 'sinhvien@huit.edu.vn',
        password: 'password123',
      );

      // Sai mật khẩu cũ -> ném ngoại lệ
      await expectLater(
        () => gateway.updatePassword(
          session: session,
          currentPassword: 'wrong_password',
          newPassword: 'newpassword456',
        ),
        throwsA(isA<SupabaseSyncException>()),
      );

      // Đúng mật khẩu cũ -> đổi thành công
      await gateway.updatePassword(
        session: session,
        currentPassword: 'password123',
        newPassword: 'newpassword456',
      );

      // Đăng nhập lại bằng mật khẩu mới thành công
      final newSession = await gateway.signIn(
        email: 'sinhvien@huit.edu.vn',
        password: 'newpassword456',
      );
      expect(newSession.userId, session.userId);

      // Quên mật khẩu gửi thông báo hợp lệ
      final resetMsg = await gateway.sendPasswordResetEmail(
        email: 'sinhvien@huit.edu.vn',
      );
      expect(resetMsg, contains('sinhvien@huit.edu.vn'));
    });

    testWidgets(
      '3. Mở Quản lý tài khoản từ Cài đặt, chỉnh sửa hồ sơ, đăng ký, đổi mật khẩu và đăng xuất không tràn ở 360x640, textScale 1.3',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final db = AppDatabase(
          executor: NativeDatabase.memory(),
          seedOnCreate: true,
          seedReferenceDate: DateTime(2026, 11, 16),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: MediaQuery(
              data: const MediaQueryData(
                size: Size(360, 640),
                textScaler: TextScaler.linear(1.3),
              ),
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                home: const AccountProfileScreen(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // 1. Chỉnh sửa hồ sơ cá nhân
        await tester.tap(find.byKey(const Key('edit_profile_button')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('edit_profile_name_input')),
          'Quang Đức',
        );
        await tester.enterText(
          find.byKey(const Key('edit_profile_bio_input')),
          'Quỹ mua laptop mới',
        );
        await tester.tap(find.byKey(const Key('profile_color_1')));
        await tester.tap(find.byKey(const Key('save_profile_button')));
        await tester.pumpAndSettle();

        expect(find.text('Quang Đức'), findsOneWidget);
        expect(find.text('Quỹ mua laptop mới'), findsOneWidget);
        final avatar = tester.widget<CircleAvatar>(
          find.byKey(const Key('profile_avatar_circle')),
        );
        expect(avatar.backgroundColor, Color(AppColors.accountPalette[1]));

        // Chờ SnackBar "Đã cập nhật hồ sơ cá nhân." tự ẩn trước khi thao tác phía dưới
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();

        // 2. Chuyển sang tab Đăng ký và tạo tài khoản
        final authSegment = find.byKey(
          const Key('account_auth_mode_segmented'),
        );
        await tester.scrollUntilVisible(
          authSegment,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Đăng ký'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('profile_email_input')),
          'quangduc@huit.edu.vn',
        );
        await tester.enterText(
          find.byKey(const Key('profile_password_input')),
          '123456',
        );
        await tester.enterText(
          find.byKey(const Key('profile_confirm_password_input')),
          '123456',
        );
        final submitBtn = find.byKey(const Key('profile_auth_submit_button'));
        await tester.scrollUntilVisible(
          submitBtn,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.drag(find.byType(ListView), const Offset(0, -120));
        await tester.pumpAndSettle();
        await tester.tap(submitBtn);
        await tester.pumpAndSettle();

        expect(find.text('quangduc@huit.edu.vn'), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();

        // 3. Đổi mật khẩu
        final changePwdTile = find.byKey(
          const Key('open_change_password_tile'),
        );
        await tester.scrollUntilVisible(
          changePwdTile,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(changePwdTile);
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('current_password_input')),
          '123456',
        );
        await tester.enterText(
          find.byKey(const Key('new_password_input')),
          '654321',
        );
        await tester.enterText(
          find.byKey(const Key('confirm_new_password_input')),
          '654321',
        );
        await tester.tap(
          find.byKey(const Key('confirm_change_password_button')),
        );
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();

        // 4. Đăng xuất
        final signOutBtn = find.byKey(const Key('profile_sign_out_button'));
        await tester.scrollUntilVisible(
          signOutBtn,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.drag(find.byType(ListView), const Offset(0, -120));
        await tester.pumpAndSettle();
        await tester.tap(signOutBtn);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('confirm_sign_out_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('profile_sign_out_button')), findsNothing);
        expect(
          find.byKey(const Key('profile_auth_submit_button')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
        await db.close();
      },
    );

    testWidgets(
      '4. Từ Cài đặt bấm vào thẻ Quản lý tài khoản mở đúng màn hình',
      (tester) async {
        final db = AppDatabase(
          executor: NativeDatabase.memory(),
          seedOnCreate: true,
          seedReferenceDate: DateTime(2026, 11, 16),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: const ExpenseManagerApp(),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('open_settings_button')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('open_account_profile_tile')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('open_account_profile_tile')));
        await tester.pumpAndSettle();

        expect(find.byType(AccountProfileScreen), findsOneWidget);
        expect(find.byKey(const Key('edit_profile_button')), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
        await db.close();
      },
    );

    test('5. Seed dữ liệu lịch sử 7 tháng (Tháng 6 -> Tháng 12/2026) giữ nguyên số dư ví chuẩn và phủ đủ biểu đồ 6 tháng', () async {
      final refDate = DateTime(2026, 12, 4, 9, 30);
      final db = AppDatabase(
        executor: NativeDatabase.memory(),
        seedOnCreate: true,
        seedReferenceDate: refDate,
        seedHistoricalMonths: true,
      );
      try {
        final repo = DriftFinanceRepository(db);
        final accounts = await repo.getActiveAccounts();
        final transactions = await repo.getActiveTransactions();

        // Tất cả 3 ví có initialBalance > 0 và số dư hiện tại đúng chuẩn
        expect(accounts.length, 3);
        for (final acc in accounts) {
          expect(acc.initialBalance, greaterThan(0));
        }

        final byId = {for (final a in accounts) a.id: a};
        expect(
          FinanceCalculator.calculateAccountBalance(
            account: byId[SeedData.accountCashId]!,
            transactions: transactions,
          ),
          1200000,
        );
        expect(
          FinanceCalculator.calculateAccountBalance(
            account: byId[SeedData.accountBankId]!,
            transactions: transactions,
          ),
          15450000,
        );
        expect(
          FinanceCalculator.calculateAccountBalance(
            account: byId[SeedData.accountEwalletId]!,
            transactions: transactions,
          ),
          8200000,
        );
        expect(
          FinanceCalculator.calculateTotalBalance(
            accounts: accounts,
            transactions: transactions,
          ),
          24850000,
        );

        // Đủ giao dịch Thu/Chi & 4 ngân sách cho từng tháng từ T6 -> T12/2026
        for (var month = 6; month <= 12; month++) {
          final inc = FinanceCalculator.calculateMonthlyIncome(
            transactions: transactions,
            month: month,
            year: 2026,
          );
          final exp = FinanceCalculator.calculateMonthlyExpense(
            transactions: transactions,
            month: month,
            year: 2026,
          );
          final budgets = await repo.getBudgetsByMonth(month, 2026);
          expect(inc, greaterThan(0));
          expect(exp, greaterThan(0));
          expect(budgets.length, 4);
        }

        // Tháng hiện tại (12/2026) khớp chính xác số liệu gốc và không có ngày tương lai
        expect(
          FinanceCalculator.calculateMonthlyIncome(
            transactions: transactions,
            month: 12,
            year: 2026,
          ),
          18000000,
        );
        expect(
          FinanceCalculator.calculateMonthlyExpense(
            transactions: transactions,
            month: 12,
            year: 2026,
          ),
          6420000,
        );
        final decTransactions = transactions.where(
          (t) =>
              t.transactionDate.year == 2026 && t.transactionDate.month == 12,
        );
        for (final tx in decTransactions) {
          expect(tx.transactionDate.day, lessThanOrEqualTo(refDate.day));
        }

        // Biểu đồ xu hướng 6 tháng gần nhất (T7 -> T12/2026) đều có Thu & Chi > 0
        final trend = FinanceCalculator.calculateLast6MonthsTrend(
          transactions: transactions,
          currentMonth: 12,
          currentYear: 2026,
        );
        expect(trend.length, 6);
        for (final item in trend) {
          expect(item.income, greaterThan(0));
          expect(item.expense, greaterThan(0));
        }

        // So sánh với tháng liền trước (T12 vs T11/2026) có dữ liệu hợp lệ
        final mom = FinanceCalculator.calculateMonthOverMonthComparison(
          transactions: transactions,
          month: 12,
          year: 2026,
        );
        expect(mom.currentExpense, 6420000);
        expect(mom.previousExpense, greaterThan(0));
        expect(mom.diffPercentage, isNotNull);
      } finally {
        await db.close();
      }
    });

    test(
      '5. Seed dữ liệu lịch sử 7 tháng (Tháng 6 -> Tháng 12/2026) giữ nguyên số dư ví chuẩn và phủ đủ biểu đồ 6 tháng',
      () async {
        final refDate = DateTime(2026, 12, 4, 9, 30);
        final db = AppDatabase(
          executor: NativeDatabase.memory(),
          seedOnCreate: true,
          seedReferenceDate: refDate,
          seedHistoricalMonths: true,
        );
        try {
          final repo = DriftFinanceRepository(db);
          final accounts = await repo.getActiveAccounts();
          final transactions = await repo.getActiveTransactions();

          // Tất cả 3 ví có initialBalance > 0 và số dư hiện tại đúng chuẩn
          expect(accounts.length, 3);
          for (final acc in accounts) {
            expect(acc.initialBalance, greaterThan(0));
          }

          final byId = {for (final a in accounts) a.id: a};
          expect(
            FinanceCalculator.calculateAccountBalance(
              account: byId[SeedData.accountCashId]!,
              transactions: transactions,
            ),
            1200000,
          );
          expect(
            FinanceCalculator.calculateAccountBalance(
              account: byId[SeedData.accountBankId]!,
              transactions: transactions,
            ),
            15450000,
          );
          expect(
            FinanceCalculator.calculateAccountBalance(
              account: byId[SeedData.accountEwalletId]!,
              transactions: transactions,
            ),
            8200000,
          );
          expect(
            FinanceCalculator.calculateTotalBalance(
              accounts: accounts,
              transactions: transactions,
            ),
            24850000,
          );

          // Đủ giao dịch Thu/Chi & 4 ngân sách cho từng tháng từ T6 -> T12/2026
          for (var month = 6; month <= 12; month++) {
            final inc = FinanceCalculator.calculateMonthlyIncome(
              transactions: transactions,
              month: month,
              year: 2026,
            );
            final exp = FinanceCalculator.calculateMonthlyExpense(
              transactions: transactions,
              month: month,
              year: 2026,
            );
            final budgets = await repo.getBudgetsByMonth(month, 2026);
            expect(inc, greaterThan(0));
            expect(exp, greaterThan(0));
            expect(budgets.length, 4);
          }

          // Tháng hiện tại (12/2026) khớp chính xác số liệu gốc và không có ngày tương lai
          expect(
            FinanceCalculator.calculateMonthlyIncome(
              transactions: transactions,
              month: 12,
              year: 2026,
            ),
            18000000,
          );
          expect(
            FinanceCalculator.calculateMonthlyExpense(
              transactions: transactions,
              month: 12,
              year: 2026,
            ),
            6420000,
          );
          final decTransactions = transactions.where(
            (t) =>
                t.transactionDate.year == 2026 &&
                t.transactionDate.month == 12,
          );
          for (final tx in decTransactions) {
            expect(tx.transactionDate.day, lessThanOrEqualTo(refDate.day));
          }

          // Biểu đồ xu hướng 6 tháng gần nhất (T7 -> T12/2026) đều có Thu & Chi > 0
          final trend = FinanceCalculator.calculateLast6MonthsTrend(
            transactions: transactions,
            currentMonth: 12,
            currentYear: 2026,
          );
          expect(trend.length, 6);
          for (final item in trend) {
            expect(item.income, greaterThan(0));
            expect(item.expense, greaterThan(0));
          }

          // So sánh với tháng liền trước (T12 vs T11/2026) có dữ liệu hợp lệ
          final mom = FinanceCalculator.calculateMonthOverMonthComparison(
            transactions: transactions,
            month: 12,
            year: 2026,
          );
          expect(mom.currentExpense, 6420000);
          expect(mom.previousExpense, greaterThan(0));
          expect(mom.diffPercentage, isNotNull);
        } finally {
          await db.close();
        }
      },
    );
  });
}
