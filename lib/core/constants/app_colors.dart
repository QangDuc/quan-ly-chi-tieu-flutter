import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Màu giao diện sáng (Light Mode) theo đúng ngữ cảnh đã chốt
  static const Color backgroundLight = Color(0xFFF6F7F4);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color surfaceVariantLight = Color(0xFFEDF0EA);
  static const Color textPrimaryLight = Color(0xFF14201B);
  static const Color textSecondaryLight = Color(0xFF5B6760);
  static const Color outlineLight = Color(0xFFD5DCD6);

  // Màu giao diện tối (Dark Mode) riêng biệt, đảm bảo tương phản >= 4.5:1
  static const Color backgroundDark = Color(0xFF0E1713);
  static const Color surfaceDark = Color(0xFF16241E);
  static const Color surfaceVariantDark = Color(0xFF1F3129);
  static const Color textPrimaryDark = Color(0xFFECF2EE);
  static const Color textSecondaryDark = Color(0xFFA9B7AE);
  static const Color outlineDark = Color(0xFF2D4238);

  // Màu thương hiệu & ngữ nghĩa nghiệp vụ
  static const Color primary = Color(0xFF0F7B5F);
  static const Color primaryLight = Color(0xFF34B891);
  static const Color balanceCardBackground = Color(0xFF0F3D31);
  static const Color onBalanceCard = Color(0xFFFFFFFF);
  static const Color onBalanceCardMuted = Color(0xCCFFFFFF);
  static const Color onBalanceCardOverlay = Color(0x26FFFFFF);
  static const Color onBalanceCardDivider = Color(0x3DFFFFFF);
  static const Color onPrimary = Color(0xFFFFFFFF);

  static const Color expense = Color(0xFFC2410C);
  static const Color expenseDark = Color(0xFFFB923C);
  static const Color warning = Color(0xFFA16207);
  static const Color warningDark = Color(0xFFFACC15);
  static const Color info = Color(0xFF1D4ED8);
  static const Color infoDark = Color(0xFF60A5FA);
  static const Color income = Color(0xFF0F7B5F);
  static const Color incomeDark = Color(0xFF34D399);

  static const List<int> accountPalette = [
    0xFF0F7B5F,
    0xFF1D4ED8,
    0xFFA16207,
    0xFFC2410C,
    0xFF7C3AED,
    0xFF0284C7,
  ];

  static const List<int> categoryPalette = [
    0xFFC2410C,
    0xFF0F7B5F,
    0xFF1D4ED8,
    0xFFA16207,
    0xFF7C3AED,
    0xFFDC2626,
  ];

  static Color expenseFor(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? expenseDark
        : expense;
  }

  static Color incomeFor(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? incomeDark
        : income;
  }

  static Color warningFor(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? warningDark
        : warning;
  }

  static Color infoFor(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? infoDark : info;
  }
}
