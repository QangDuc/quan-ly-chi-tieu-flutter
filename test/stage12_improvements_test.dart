import 'dart:io';

import 'package:drift/native.dart';
import 'package:expense_manager/core/providers/finance_providers.dart';
import 'package:expense_manager/core/services/app_settings_storage_service.dart';
import 'package:expense_manager/core/theme/app_theme.dart';
import 'package:expense_manager/data/database/app_database.dart';
import 'package:expense_manager/data/database/seed_data.dart';
import 'package:expense_manager/data/repositories/drift_finance_repository.dart';
import 'package:expense_manager/domain/models/domain_models.dart';
import 'package:expense_manager/domain/services/finance_calculator.dart';
import 'package:expense_manager/features/accounts/presentation/accounts_screen.dart';
import 'package:expense_manager/features/categories/presentation/categories_screen.dart';
import 'package:expense_manager/features/reports/presentation/reports_screen.dart';
import 'package:expense_manager/features/settings/services/json_backup_service.dart';
import 'package:expense_manager/features/transactions/presentation/recurring_rules_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Giai đoạn 12 - Kiểm tra Hoàn thiện 3 Nhóm Cải tiến', () {
    test('1. AppSettingsStorageService lưu và đọc bền vững Dark Mode, Ngôn ngữ, Khóa app và Session Supabase', () async {
      final tempDir = await Directory.systemTemp.createTemp('em_settings_');
      try {
        const settings = PersistedAppSettings(
          isDarkMode: true,
          languageCode: 'en',
          appLockEnabled: true,
          supabaseUrl: 'https://demo.supabase.co',
          supabaseAnonKey: 'anon-key-123',
          useDemoBackend: false,
          autoSyncEnabled: true,
          session: PersistedSupabaseSession(
            userId: 'u-1',
            email: 'test@huit.edu.vn',
            accessToken: 'tok-abc',
          ),
        );

        await AppSettingsStorageService.save(
          settings,
          directoryOverride: () async => tempDir,
        );
        final loaded = await AppSettingsStorageService.load(
          directoryOverride: () async => tempDir,
        );

        expect(loaded.isDarkMode, isTrue);
        expect(loaded.languageCode, 'en');
        expect(loaded.appLockEnabled, isTrue);
        expect(loaded.supabaseUrl, 'https://demo.supabase.co');
        expect(loaded.supabaseAnonKey, 'anon-key-123');
        expect(loaded.useDemoBackend, isFalse);
        expect(loaded.autoSyncEnabled, isTrue);
        expect(loaded.session?.email, 'test@huit.edu.vn');
        expect(loaded.session?.userId, 'u-1');
      } finally {
        await tempDir.delete(recursive: true);
      }
    });

    test('2. JsonBackupService sao lưu & khôi phục đủ 5 bảng và bảo toàn tổng số dư 24.850.000 ₫', () async {
      final refDate = DateTime(2026, 11, 16);
      final dbSrc = AppDatabase(
        executor: NativeDatabase.memory(),
        seedOnCreate: true,
        seedReferenceDate: refDate,
      );
      final dbDest = AppDatabase(
        executor: NativeDatabase.memory(),
        seedOnCreate: false,
      );

      try {
        final repoSrc = DriftFinanceRepository(dbSrc);
        final repoDest = DriftFinanceRepository(dbDest);

        await repoSrc.saveRecurringRule(
          RecurringRuleModel(
            id: 'rule-json-1',
            type: TransactionType.expense,
            amount: 200000,
            accountId: SeedData.accountCashId,
            categoryId: SeedData.catFoodId,
            note: 'Định kỳ mẫu',
            frequency: RecurringFrequency.monthly,
            anchorDay: 16,
            nextRunDate: refDate,
            createdAt: refDate,
            updatedAt: refDate,
          ),
        );

        final jsonText = await JsonBackupService.generateBackupJson(repoSrc);
        final restoredCount = await JsonBackupService.restoreFromBackupJson(
          repoDest,
          jsonText,
        );
        expect(restoredCount, greaterThan(10));

        final accountsDest = await repoDest.getActiveAccounts();
        final txDest = await repoDest.getActiveTransactions();
        final rulesDest = await repoDest.getActiveRecurringRules();

        expect(
          FinanceCalculator.calculateTotalBalance(
            accounts: accountsDest,
            transactions: txDest,
          ),
          24850000,
        );
        expect(rulesDest.any((r) => r.id == 'rule-json-1'), isTrue);
      } finally {
        await dbSrc.close();
        await dbDest.close();
      }
    });

    testWidgets(
      '3. AccountsScreen và CategoriesScreen hiển thị & khôi phục Ví / Danh mục đã lưu trữ (isArchived = true)',
      (tester) async {
        final refDate = DateTime(2026, 11, 16);
        final db = AppDatabase(
          executor: NativeDatabase.memory(),
          seedOnCreate: true,
          seedReferenceDate: refDate,
        );
        final repo = DriftFinanceRepository(db);

        // Ví Tiền mặt và Danh mục Ăn uống đều đã có giao dịch -> khi xóa sẽ chuyển sang isArchived = true
        await repo.deleteOrArchiveAccount(SeedData.accountCashId, now: refDate);
        await repo.deleteOrArchiveCategory(SeedData.catFoodId, now: refDate);

        // Kiểm tra AccountsScreen
        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const AccountsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final restoreAccBtn = find.byKey(
          const Key('restore_account_${SeedData.accountCashId}'),
        );
        await tester.scrollUntilVisible(
          restoreAccBtn,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(restoreAccBtn, findsOneWidget);

        await tester.tap(restoreAccBtn);
        await tester.pumpAndSettle();
        expect(restoreAccBtn, findsNothing);

        // Kiểm tra CategoriesScreen
        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const CategoriesScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final restoreCatBtn = find.byKey(
          const Key('restore_category_${SeedData.catFoodId}'),
        );
        await tester.scrollUntilVisible(
          restoreCatBtn,
          200,
          scrollable: find.descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.pumpAndSettle();
        expect(restoreCatBtn, findsOneWidget);

        await tester.tap(restoreCatBtn);
        await tester.pumpAndSettle();
        expect(restoreCatBtn, findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
        await db.close();
      },
    );

    testWidgets(
      '4. RecurringRulesScreen chọn danh mục/bật-tắt & ReportsScreen chuyển PieChart Chi/Thu + Top chi tiêu ở 360x640',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final refDate = DateTime(2026, 11, 16);
        final db = AppDatabase(
          executor: NativeDatabase.memory(),
          seedOnCreate: true,
          seedReferenceDate: refDate,
        );

        // 4a. Kiểm tra RecurringRulesScreen: tạo quy tắc có dropdown danh mục & bật/tắt Switch
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              currentReferenceDateProvider.overrideWithValue(refDate),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const MediaQuery(
                data: MediaQueryData(
                  size: Size(360, 640),
                  textScaler: TextScaler.linear(1.3),
                  disableAnimations: true,
                ),
                child: RecurringRulesScreen(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('add_recurring_rule_fab')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('recurring_category_dropdown')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('recurring_next_run_date_tile')),
          findsOneWidget,
        );

        await tester.enterText(
          find.byKey(const Key('recurring_amount_input')),
          '150000',
        );
        await tester.enterText(
          find.byKey(const Key('recurring_note_input')),
          'Tiền mạng',
        );
        await tester.tap(find.byKey(const Key('save_recurring_rule_button')));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final savedRules = await db.recurringRulesDao.getActiveRules();
        expect(savedRules.length, 1);
        final ruleId = savedRules.first.id;

        await tester.tap(find.byKey(Key('toggle_recurring_rule_$ruleId')));
        await tester.pumpAndSettle();
        final activeRulesAfterToggle = await db.recurringRulesDao
            .getActiveRules();
        expect(activeRulesAfterToggle, isEmpty);

        // 4b. Kiểm tra ReportsScreen: chuyển PieChart sang Thu nhập & Top khoản chi lớn nhất
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              currentReferenceDateProvider.overrideWithValue(refDate),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const MediaQuery(
                data: MediaQueryData(
                  size: Size(360, 640),
                  textScaler: TextScaler.linear(1.3),
                  disableAnimations: true,
                ),
                child: ReportsScreen(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        final segmented = find.byKey(const Key('report_pie_type_segmented'));
        await tester.scrollUntilVisible(
          segmented,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(of: segmented, matching: find.text('Thu nhập')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Cơ cấu thu nhập theo danh mục'), findsOneWidget);

        final topCard = find.byKey(const Key('report_top_expenses_card'));
        await tester.scrollUntilVisible(
          topCard,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(topCard, findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
        await db.close();
      },
    );
  });
}
