import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/constants/app_colors.dart';
import 'core/localization/app_strings.dart';
import 'core/router/app_router.dart';
import 'core/services/app_lock_service.dart';
import 'core/theme/app_theme.dart';
import 'features/settings/presentation/settings_screen.dart';
import 'features/transactions/services/recurring_transaction_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await RecurringTransactionService.initializeWorkmanager();
  runApp(const ProviderScope(child: ExpenseManagerApp()));
}

class ExpenseManagerApp extends ConsumerWidget {
  const ExpenseManagerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
                      color: Colors.white,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      AppStrings.isEnglish(locale)
                          ? 'Application Locked'
                          : 'Ứng dụng đang khóa bảo mật',
                      style: const TextStyle(
                        color: Colors.white,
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
                      label: Text(
                        AppStrings.isEnglish(locale)
                            ? 'Unlock with Biometrics / PIN'
                            : 'Mở khóa bằng Vân tay / Mã PIN',
                      ),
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
