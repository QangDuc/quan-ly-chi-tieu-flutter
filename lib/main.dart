import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/config/supabase_config.dart';
import 'core/constants/app_colors.dart';
import 'core/localization/app_strings.dart';
import 'core/router/app_router.dart';
import 'core/services/app_lock_service.dart';
import 'core/services/app_settings_storage_service.dart';
import 'core/theme/app_theme.dart';
import 'data/database/app_database.dart';
import 'data/repositories/drift_finance_repository.dart';
import 'features/settings/presentation/settings_screen.dart';
import 'features/transactions/services/recurring_transaction_service.dart';

Future<void> _processDueRecurringOnStartup() async {
  final db = AppDatabase();
  try {
    final repo = DriftFinanceRepository(db);
    await RecurringTransactionService.processDueRules(
      repository: repo,
      now: DateTime.now(),
    );
  } catch (_) {
    // Bỏ qua lỗi đọc DB lúc khởi động để không chặn mở app
  } finally {
    await db.close();
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await RecurringTransactionService.initializeWorkmanager();
  var persistedSettings = await AppSettingsStorageService.load();
  if (persistedSettings.supabaseUrl.trim().isEmpty &&
      persistedSettings.supabaseAnonKey.trim().isEmpty &&
      persistedSettings.session == null) {
    persistedSettings = persistedSettings.copyWith(
      supabaseUrl: SupabaseConfig.defaultUrl,
      supabaseAnonKey: SupabaseConfig.defaultAnonKey,
      useDemoBackend: false,
    );
    await AppSettingsStorageService.save(persistedSettings);
  }
  await _processDueRecurringOnStartup();
  runApp(
    ProviderScope(
      overrides: [
        persistedAppSettingsProvider.overrideWithValue(persistedSettings),
      ],
      child: const ExpenseManagerApp(),
    ),
  );
}

class ExpenseManagerApp extends ConsumerStatefulWidget {
  const ExpenseManagerApp({super.key});

  @override
  ConsumerState<ExpenseManagerApp> createState() => _ExpenseManagerAppState();
}

class _ExpenseManagerAppState extends ConsumerState<ExpenseManagerApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      final lockState = ref.read(appLockProvider);
      if (lockState.isEnabled && !lockState.isLocked) {
        ref.read(appLockProvider.notifier).lockNow();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);
    final locale = ref.watch(appLocaleProvider);
    final lockState = ref.watch(appLockProvider);

    return MaterialApp.router(
      title: 'Quản lý chi tiêu',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      routerConfig: router,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('vi', 'VN'), Locale('en', 'US')],
      locale: locale,
      builder: (context, child) {
        if (lockState.isEnabled && lockState.isLocked) {
          return Scaffold(
            backgroundColor: AppColors.balanceCardBackground,
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.lock_outline,
                      size: 64,
                      color: AppColors.onBalanceCard,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      AppStrings.appLockedTitle(locale),
                      style: const TextStyle(
                        color: AppColors.onBalanceCard,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      key: const Key('unlock_app_button'),
                      onPressed: () {
                        ref.read(appLockProvider.notifier).unlock();
                      },
                      icon: const Icon(Icons.fingerprint),
                      label: Text(AppStrings.unlockWithBiometrics(locale)),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        return child ?? const SizedBox.shrink();
      },
    );
  }
}
