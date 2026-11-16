import 'package:flutter/material.dart';

/// Design tokens theo lưới 8dp và chuẩn bo góc Material 3.
class AppSpacing {
  AppSpacing._();

  static const double xxs = 4.0;
  static const double sm = 8.0;
  static const double md = 16.0;
  static const double lg = 24.0;
  static const double xl = 32.0;

  static const double cardRadius = 16.0;
  static const double balanceCardRadius = 20.0;
  static const double inputRadius = 12.0;
  static const double minTouchTarget = 48.0;

  static const EdgeInsets screenPadding = EdgeInsets.all(md);
  static const EdgeInsets cardPadding = EdgeInsets.all(md);
  static const EdgeInsets balanceCardPadding = EdgeInsets.all(20.0);
}
