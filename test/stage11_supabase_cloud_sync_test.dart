import 'package:drift/native.dart';
import 'package:expense_manager/core/providers/finance_providers.dart';
import 'package:expense_manager/core/theme/app_theme.dart';
import 'package:expense_manager/data/database/app_database.dart';
import 'package:expense_manager/data/repositories/drift_finance_repository.dart';
import 'package:expense_manager/domain/models/domain_models.dart';
import 'package:expense_manager/domain/services/finance_calculator.dart';
import 'package:expense_manager/features/cloud_sync/presentation/cloud_sync_screen.dart';
import 'package:expense_manager/features/cloud_sync/services/supabase_sync_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Giai đoạn 11 - Kiểm tra Supabase Cloud Sync (Auth + PostgreSQL)', () {
    test('1. Đăng ký, đăng nhập, đăng xuất Supabase Auth và ánh xạ JSON 2 chiều cho cả 5 bảng', () async {
      final store = InMemorySupabaseStore();
      final gateway = InMemorySupabaseRemoteGateway(store);

      final session = await gateway.signUp(
        email: 'sinhvien@example.com',
        password: 'password123',
      );
      expect(session.email, 'sinhvien@example.com');
      expect(session.userId, isNotEmpty);
      expect(session.accessToken, isNotEmpty);

      await gateway.signOut(session.accessToken);
      final signedIn = await gateway.signIn(
        email: 'sinhvien@example.com',
        password: 'password123',
      );
      expect(signedIn.userId, session.userId);

      final t0 = DateTime(2026, 11, 16, 10, 0, 0);
      final delTime = DateTime(2026, 11, 16, 11, 0, 0);

      final account = AccountModel(
        id: 'acc_test',
        name: 'Ví Vietcombank',
        type: AccountType.bank,
        initialBalance: 15450000,
        colorValue: 0xFF1D4ED8,
        iconCode: 0xe84f,
        isArchived: true,
        createdAt: t0,
        updatedAt: t0,
      );
      final mappedAcc = SupabaseRecordMapper.accountFromJson(
        SupabaseRecordMapper.accountToJson(account, session.userId),
      );
      expect(mappedAcc.id, account.id);
      expect(mappedAcc.initialBalance, 15450000);
      expect(mappedAcc.colorValue, 0xFF1D4ED8);
      expect(mappedAcc.isArchived, true);

      final category = CategoryModel(
        id: 'cat_test',
        name: 'Ăn uống',
        type: CategoryType.expense,
        colorValue: 0xFFC2410C,
        iconCode: 0xe56c,
        isDefault: true,
        isArchived: false,
        createdAt: t0,
        updatedAt: t0,
      );
      final mappedCat = SupabaseRecordMapper.categoryFromJson(
        SupabaseRecordMapper.categoryToJson(category, session.userId),
      );
      expect(mappedCat.id, category.id);
      expect(mappedCat.type, CategoryType.expense);
      expect(mappedCat.isDefault, true);

      final rule = RecurringRuleModel(
        id: 'rule_test',
        type: TransactionType.expense,
        amount: 3500000,
        accountId: account.id,
        categoryId: category.id,
        note: 'Tiền nhà',
        frequency: RecurringFrequency.monthly,
        anchorDay: 31,
        nextRunDate: DateTime(2026, 11, 30),
        isActive: true,
        createdAt: t0,
        updatedAt: t0,
      );
      final mappedRule = SupabaseRecordMapper.recurringRuleFromJson(
        SupabaseRecordMapper.recurringRuleToJson(rule, session.userId),
      );
      expect(mappedRule.anchorDay, 31);
      expect(mappedRule.amount, 3500000);
      expect(mappedRule.frequency, RecurringFrequency.monthly);

      final budget = BudgetModel(
        id: 'b_test',
        categoryId: category.id,
        amountLimit: 3000000,
        month: 11,
        year: 2026,
        notified80: true,
        notified100: false,
        createdAt: t0,
        updatedAt: t0,
      );
      final mappedBudget = SupabaseRecordMapper.budgetFromJson(
        SupabaseRecordMapper.budgetToJson(budget, session.userId),
      );
      expect(mappedBudget.amountLimit, 3000000);
      expect(mappedBudget.notified80, true);

      final tx = TransactionModel(
        id: 'tx_test',
        type: TransactionType.expense,
        amount: 125000,
        accountId: account.id,
        categoryId: category.id,
        transactionDate: t0,
        note: 'Bữa trưa',
        recurringRuleId: rule.id,
        createdAt: t0,
        updatedAt: delTime,
        deletedAt: delTime,
      );
      final mappedTx = SupabaseRecordMapper.transactionFromJson(
        SupabaseRecordMapper.transactionToJson(tx, session.userId),
      );
      expect(mappedTx.amount, 125000);
      expect(mappedTx.deletedAt, isNotNull);
      expect(mappedTx.recurringRuleId, rule.id);
    });

    test('2. Đồng bộ 2 chiều Last-Write-Wins giữa Thiết bị A và Thiết bị B bảo toàn bộ số chuẩn và xóa mềm', () async {
      final refDate = DateTime(2026, 11, 16);
      final dbA = AppDatabase(
        executor: NativeDatabase.memory(),
        seedOnCreate: true,
        seedReferenceDate: refDate,
      );
      final dbB = AppDatabase(
        executor: NativeDatabase.memory(),
        seedOnCreate: false,
      );

      try {
        final repoA = DriftFinanceRepository(dbA);
        final repoB = DriftFinanceRepository(dbB);

        final store = InMemorySupabaseStore();
        final gateway = InMemorySupabaseRemoteGateway(store);
        final sessionA = await gateway.signUp(
          email: 'sync@example.com',
          password: 'secret123',
        );
        final sessionB = await gateway.signIn(
          email: 'sync@example.com',
          password: 'secret123',
        );

        final syncA = SupabaseSyncService(repository: repoA, gateway: gateway);
        final syncB = SupabaseSyncService(repository: repoB, gateway: gateway);

        // Thiết bị A đẩy toàn bộ dữ liệu mẫu lên Supabase
        final pushRes = await syncA.syncAll(session: sessionA);
        expect(pushRes.pushedCount, greaterThan(0));
        expect(pushRes.pulledCount, 0);

        // Đồng bộ lại ngay -> không thừa bản ghi pushed/pulled nào (idempotent)
        final idleRes = await syncA.syncAll(session: sessionA);
        expect(idleRes.pushedCount, 0);
        expect(idleRes.pulledCount, 0);

        // Thiết bị B trống kéo toàn bộ dữ liệu về -> tổng tài sản khớp 24.850.000 ₫
        final pullRes = await syncB.syncAll(session: sessionB);
        expect(pullRes.pulledCount, pushRes.pushedCount);
        expect(pullRes.pushedCount, 0);

        final accountsB = await repoB.getActiveAccounts();
        final txB = await repoB.getActiveTransactions();
        final totalBalanceB = FinanceCalculator.calculateTotalBalance(
          accounts: accountsB,
          transactions: txB,
        );
        expect(totalBalanceB, 24850000);

        // Thiết bị A thêm 1 giao dịch chi 50.000 ₫ và xóa mềm 1 giao dịch có sẵn (updatedAt mới hơn)
        final newerTime = DateTime.now().add(const Duration(minutes: 10));
        final targetToDelete = (await repoA.getActiveTransactions()).first;
        await repoA.softDeleteTransaction(targetToDelete.id, now: newerTime);

        final newTx = TransactionModel(
          id: 'tx_sync_extra',
          type: TransactionType.expense,
          amount: 50000,
          accountId: accountsB.first.id,
          categoryId: (await repoA.getActiveCategories(
            type: CategoryType.expense,
          )).first.id,
          transactionDate: refDate,
          note: 'Cà phê đồng bộ',
          createdAt: newerTime,
          updatedAt: newerTime,
        );
        await repoA.saveTransaction(newTx);

        final pushUpdateRes = await syncA.syncAll(session: sessionA);
        expect(pushUpdateRes.pushedCount, 2);

        final pullUpdateRes = await syncB.syncAll(session: sessionB);
        expect(pullUpdateRes.pulledCount, 2);

        final txBAfter = await repoB.getActiveTransactions();
        expect(txBAfter.any((t) => t.id == 'tx_sync_extra'), isTrue);
        expect(txBAfter.any((t) => t.id == targetToDelete.id), isFalse);
      } finally {
        await dbA.close();
        await dbB.close();
      }
    });

    testWidgets(
      '3. CloudSyncScreen không tràn ở 360x640, textScaler 1.3 và thực hiện đăng ký + đồng bộ',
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
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              currentReferenceDateProvider.overrideWithValue(
                DateTime(2026, 11, 16),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const MediaQuery(
                data: MediaQueryData(
                  size: Size(360, 640),
                  textScaler: TextScaler.linear(1.3),
                  disableAnimations: true,
                ),
                child: CloudSyncScreen(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        await tester.enterText(
          find.byKey(const Key('cloud_email_input')),
          'demo@huit.edu.vn',
        );
        await tester.enterText(
          find.byKey(const Key('cloud_password_input')),
          '123456',
        );
        await tester.scrollUntilVisible(
          find.byKey(const Key('cloud_sign_up_button')),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('cloud_sign_up_button')));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('cloud_sync_now_button')), findsOneWidget);

        await tester.scrollUntilVisible(
          find.byKey(const Key('cloud_sync_now_button')),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('cloud_sync_now_button')));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const Key('cloud_last_sync_result_card')),
          findsOneWidget,
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
        await db.close();
      },
    );
  });
}
