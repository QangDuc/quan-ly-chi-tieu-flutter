import 'package:flutter/material.dart';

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
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
      side:
          borderSide ??
          BorderSide(color: theme.colorScheme.outline.withValues(alpha: 0.65)),
    );

    return Card(
      color: color ?? theme.colorScheme.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: shape,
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
    );
  }
}
