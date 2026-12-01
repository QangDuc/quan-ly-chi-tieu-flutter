import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/app_settings_storage_service.dart';

class LocaleNotifier extends Notifier<Locale> {
  @override
  Locale build() {
    final code = ref.read(persistedAppSettingsProvider).languageCode;
    return code == 'en' ? const Locale('en', 'US') : const Locale('vi', 'VN');
  }

  void setLocale(Locale locale) {
    state = locale;
    AppSettingsStorageService.update(
      (s) => s.copyWith(languageCode: locale.languageCode),
    );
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

  static String cloudSyncTitle(Locale l) =>
      isEnglish(l) ? 'Cloud Sync (Supabase)' : 'Đồng bộ đám mây (Supabase)';
  static String cloudSyncSubtitleDisconnected(Locale l) => isEnglish(l)
      ? 'Sign in to sync data with PostgreSQL'
      : 'Đăng nhập để đồng bộ dữ liệu lên PostgreSQL';

  // Màn Giao dịch & Form giao dịch
  static String transactionsTitle(Locale l) =>
      isEnglish(l) ? 'Transactions' : 'Giao dịch';
  static String recurringRulesTitle(Locale l) =>
      isEnglish(l) ? 'Recurring Rules' : 'Giao dịch định kỳ';
  static String addTransactionTitle(Locale l) =>
      isEnglish(l) ? 'Add Transaction' : 'Thêm giao dịch';
  static String editTransactionTitle(Locale l) =>
      isEnglish(l) ? 'Edit Transaction' : 'Sửa giao dịch';
  static String searchTransactionsHint(Locale l) => isEnglish(l)
      ? 'Search by note, category, wallet...'
      : 'Tìm theo ghi chú, danh mục, ví...';
  static String scanReceiptLabel(Locale l) =>
      isEnglish(l) ? 'Scan Receipt' : 'Quét hóa đơn';

  // Màn Ngân sách & Báo cáo
  static String budgetsTitle(Locale l) =>
      isEnglish(l) ? 'Budgets' : 'Ngân sách';
  static String setupBudgetLabel(Locale l) =>
      isEnglish(l) ? 'Set Budget' : 'Thiết lập ngân sách';
  static String reportsTitle(Locale l) => isEnglish(l) ? 'Reports' : 'Báo cáo';
  static String exportCsvLabel(Locale l) =>
      isEnglish(l) ? 'Export CSV' : 'Xuất CSV';
  static String expenseBreakdownTitle(Locale l) =>
      isEnglish(l) ? 'Expense Breakdown' : 'Cơ cấu chi tiêu theo danh mục';
  static String incomeBreakdownTitle(Locale l) =>
      isEnglish(l) ? 'Income Breakdown' : 'Cơ cấu thu nhập theo danh mục';
  static String topExpensesTitle(Locale l) => isEnglish(l)
      ? 'Top Expenses in Period'
      : 'Top khoản chi lớn nhất trong kỳ';

  // Màn Ví & Danh mục & Lưu trữ
  static String accountsTitle(Locale l) =>
      isEnglish(l) ? 'Accounts & Wallets' : 'Tài khoản và Ví';
  static String categoriesTitle(Locale l) =>
      isEnglish(l) ? 'Income / Expense Categories' : 'Danh mục Thu / Chi';
  static String archivedAccountsTitle(Locale l) =>
      isEnglish(l) ? 'Archived Wallets' : 'Ví đã lưu trữ';
  static String archivedCategoriesTitle(Locale l) =>
      isEnglish(l) ? 'Archived Categories' : 'Danh mục đã lưu trữ';
  static String restoreLabel(Locale l) =>
      isEnglish(l) ? 'Restore' : 'Khôi phục';

  // Sao lưu JSON Offline
  static String jsonBackupTitle(Locale l) => isEnglish(l)
      ? 'Offline JSON Backup & Restore'
      : 'Sao lưu & Khôi phục JSON (Offline)';
  static String jsonBackupSubtitle(Locale l) => isEnglish(l)
      ? 'Export or import all 5 tables locally'
      : 'Xuất hoặc nhập lại toàn bộ 5 bảng dữ liệu';
  static String exportJsonLabel(Locale l) =>
      isEnglish(l) ? 'Export JSON' : 'Xuất JSON';
  static String restoreJsonLabel(Locale l) =>
      isEnglish(l) ? 'Restore JSON' : 'Khôi phục JSON';

  // Quản lý Tài khoản Cá nhân
  static String accountManagementTitle(Locale l) =>
      isEnglish(l) ? 'Account Management' : 'Quản lý tài khoản';
  static String accountManagementSubtitleGuest(Locale l) => isEnglish(l)
      ? 'Profile, sign in & password security'
      : 'Hồ sơ cá nhân, đăng nhập & đổi mật khẩu';
  static String guestAccountLabel(Locale l) =>
      isEnglish(l) ? 'Guest Account' : 'Người dùng khách';
  static String editProfileLabel(Locale l) =>
      isEnglish(l) ? 'Edit Profile' : 'Chỉnh sửa hồ sơ';
  static String changePasswordLabel(Locale l) =>
      isEnglish(l) ? 'Change Password' : 'Đổi mật khẩu';
  static String forgotPasswordLabel(Locale l) =>
      isEnglish(l) ? 'Forgot password?' : 'Quên mật khẩu?';
  static String accountStatsTitle(Locale l) =>
      isEnglish(l) ? 'Account Activity' : 'Thống kê tài khoản';
}
