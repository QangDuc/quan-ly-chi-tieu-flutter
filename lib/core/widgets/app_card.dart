import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../theme/app_spacing.dart';

class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final Color? color;
  final BorderSide? borderSide;

  const AppCard({
    super.key,
    required this.child,
    this.padding,
    this.onTap,
    this.color,
    this.borderSide,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final resolvedBorder =
        borderSide ??
        BorderSide(
          color: theme.colorScheme.outline.withValues(
            alpha: isDark ? 0.8 : 0.6,
          ),
        );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
      side: resolvedBorder,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        boxShadow: [
          BoxShadow(
            color: AppColors.cardShadowFor(context),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Card(
        color: color ?? theme.colorScheme.surface,
        surfaceTintColor: AppColors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: onTap != null
            ? InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
                child: Padding(
                  padding: padding ?? AppSpacing.cardPadding,
                  child: child,
                ),
              )
            : Padding(padding: padding ?? AppSpacing.cardPadding, child: child),
      ),
    );
  }
}

/// Thẻ Hero nổi bật cho Tổng số dư, Ngân sách, Báo cáo và Cloud Sync
/// theo phong cách Emerald Fintech với nền gradient, viền sáng nhẹ và bóng đổ sâu.
class HeroBalanceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;

  const HeroBalanceCard({super.key, required this.child, this.padding});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.balanceCardBackground,
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.circular(AppSpacing.balanceCardRadius),
        border: Border.all(color: AppColors.onBalanceCardDivider, width: 1),
        boxShadow: [
          BoxShadow(
            color: AppColors.cardShadowFor(context),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppSpacing.balanceCardRadius),
        child: Stack(
          children: [
            Positioned(
              right: -36,
              top: -36,
              child: IgnorePointer(
                child: Container(
                  width: 128,
                  height: 128,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.balanceCardHighlight,
                  ),
                ),
              ),
            ),
            Padding(
              padding: padding ?? AppSpacing.balanceCardPadding,
              child: child,
            ),
          ],
        ),
      ),
    );
  }
}
