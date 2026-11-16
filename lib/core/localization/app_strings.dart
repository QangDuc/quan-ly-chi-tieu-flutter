import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class LocaleNotifier extends Notifier<Locale> {
  @override
  Locale build() => const Locale('vi', 'VN');

  void setLocale(Locale locale) {
    state = locale;
  }
}

final appLocaleProvider = NotifierProvider<LocaleNotifier, Locale>(
  LocaleNotifier.new,
);

class AppStrings {
  AppStrings._();

  static bool isEnglish(Locale locale) => locale.languageCode == 'en';

  static String navOverview(Locale l) =>
      isEnglish(l) ? 'Overview' : 'Tổng quan';
  static String navTransactions(Locale l) =>
      isEnglish(l) ? 'Transactions' : 'Giao dịch';
  static String navAdd(Locale l) => isEnglish(l) ? 'Add' : 'Thêm';
  static String navBudgets(Locale l) => isEnglish(l) ? 'Budgets' : 'Ngân sách';
  static String navReports(Locale l) => isEnglish(l) ? 'Reports' : 'Báo cáo';

  static String totalBalance(Locale l) =>
      isEnglish(l) ? 'Total Balance' : 'Tổng số dư';
  static String accountsAndWallets(Locale l) =>
      isEnglish(l) ? 'Accounts & Wallets' : 'Tài khoản & Ví';
  static String monthlyIncome(Locale l) =>
      isEnglish(l) ? 'Monthly Income' : 'Thu tháng này';
  static String monthlyExpense(Locale l) =>
      isEnglish(l) ? 'Monthly Expense' : 'Chi tháng này';
  static String walletChipsTitle(Locale l) =>
      isEnglish(l) ? 'My Wallets' : 'Danh sách ví';
  static String expensePieTitle(Locale l) =>
      isEnglish(l) ? 'Expense by Category' : 'Chi tiêu theo danh mục';
  static String recentTransactionsTitle(Locale l) =>
      isEnglish(l) ? 'Recent Transactions' : 'Giao dịch gần đây';

  static String settingsTitle(Locale l) =>
      isEnglish(l) ? 'Settings' : 'Cài đặt';
  static String darkModeTitle(Locale l) =>
      isEnglish(l) ? 'Dark Mode' : 'Chế độ tối (Dark Mode)';
  static String darkModeSubtitle(Locale l) => isEnglish(l)
      ? 'Switch between Light and Dark theme'
      : 'Chuyển đổi giao diện Sáng / Tối';
  static String languageTitle(Locale l) =>
      isEnglish(l) ? 'Language (Ngôn ngữ)' : 'Ngôn ngữ (Language)';
  static String appLockTitle(Locale l) => isEnglish(l)
      ? 'Biometric / Device App Lock'
      : 'Khóa ứng dụng (Vân tay / Mã PIN)';
  static String appLockSubtitle(Locale l) => isEnglish(l)
      ? 'Protect your financial data with local_auth'
      : 'Bảo vệ dữ liệu chi tiêu bằng xác thực thiết bị';

  static String appLockedTitle(Locale l) =>
      isEnglish(l) ? 'Application Locked' : 'Ứng dụng đang khóa bảo mật';
  static String unlockWithBiometrics(Locale l) => isEnglish(l)
      ? 'Unlock with Biometrics / PIN'
      : 'Mở khóa bằng Vân tay / Mã PIN';
}
