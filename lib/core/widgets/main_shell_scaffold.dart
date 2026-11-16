import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../constants/app_colors.dart';
import '../localization/app_strings.dart';
import '../theme/app_spacing.dart';

class MainShellScaffold extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const MainShellScaffold({super.key, required this.navigationShell});

  void _onTabSelected(int branchIndex) {
    navigationShell.goBranch(
      branchIndex,
      initialLocation: branchIndex == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(appLocaleProvider);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final currentBranch = navigationShell.currentIndex;

    return Scaffold(
      body: AnimatedSwitcher(
        duration: disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 240),
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        child: KeyedSubtree(
          key: ValueKey<int>(currentBranch),
          child: navigationShell,
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: Semantics(
        button: true,
        label: AppStrings.navAdd(locale),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 56,
              height: 56,
              child: FloatingActionButton(
                key: const Key('center_add_fab'),
                tooltip: AppStrings.navAdd(locale),
                elevation: 2,
                shape: const CircleBorder(),
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.onPrimary,
                onPressed: () => context.push('/transactions/add'),
                child: const Icon(Icons.add, size: 28),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              AppStrings.navAdd(locale),
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(fontSize: 11, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomAppBar(
        padding: EdgeInsets.zero,
        height: 72,
        notchMargin: AppSpacing.sm,
        shape: const CircularNotchedRectangle(),
        color: Theme.of(context).navigationBarTheme.backgroundColor,
        child: Row(
          children: [
            Expanded(
              child: _NavTabButton(
                icon: Icons.dashboard_outlined,
                selectedIcon: Icons.dashboard,
                label: AppStrings.navOverview(locale),
                isSelected: currentBranch == 0,
                onTap: () => _onTabSelected(0),
              ),
            ),
            Expanded(
              child: _NavTabButton(
                icon: Icons.receipt_long_outlined,
                selectedIcon: Icons.receipt_long,
                label: AppStrings.navTransactions(locale),
                isSelected: currentBranch == 1,
                onTap: () => _onTabSelected(1),
              ),
            ),
            const SizedBox(width: 68),
            Expanded(
              child: _NavTabButton(
                icon: Icons.pie_chart_outline,
                selectedIcon: Icons.pie_chart,
                label: AppStrings.navBudgets(locale),
                isSelected: currentBranch == 2,
                onTap: () => _onTabSelected(2),
              ),
            ),
            Expanded(
              child: _NavTabButton(
                icon: Icons.bar_chart_outlined,
                selectedIcon: Icons.bar_chart,
                label: AppStrings.navReports(locale),
                isSelected: currentBranch == 3,
                onTap: () => _onTabSelected(3),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavTabButton extends StatelessWidget {
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _NavTabButton({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final activeColor = colorScheme.primary;
    final inactiveColor = colorScheme.onSurfaceVariant;
    final color = isSelected ? activeColor : inactiveColor;

    return Semantics(
      selected: isSelected,
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? activeColor.withValues(alpha: 0.14)
                      : null,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  isSelected ? selectedIcon : icon,
                  color: color,
                  size: 22,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
