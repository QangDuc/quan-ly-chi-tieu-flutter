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
      floatingActionButtonLocation: const _LoweredCenterDockedFabLocation(),
      floatingActionButton: Semantics(
        button: true,
        label: AppStrings.navAdd(locale),
        child: SizedBox(
          width: 50,
          height: 50,
          child: FloatingActionButton(
            key: const Key('center_add_fab'),
            tooltip: AppStrings.navAdd(locale),
            elevation: 2,
            shape: const CircleBorder(),
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.onPrimary,
            onPressed: () => context.push('/transactions/add'),
            child: const Icon(Icons.add, size: 26),
          ),
        ),
      ),
      bottomNavigationBar: BottomAppBar(
        padding: EdgeInsets.zero,
        height: 72,
        notchMargin: 5,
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
            SizedBox(
              width: 68,
              child: InkWell(
                onTap: () => context.push('/transactions/add'),
                borderRadius: BorderRadius.circular(12),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      AppStrings.navAdd(locale),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ),
            ),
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

class _LoweredCenterDockedFabLocation extends FloatingActionButtonLocation {
  const _LoweredCenterDockedFabLocation();

  @override
  Offset getOffset(ScaffoldPrelayoutGeometry scaffoldGeometry) {
    final base = FloatingActionButtonLocation.centerDocked.getOffset(
      scaffoldGeometry,
    );
    return Offset(base.dx, base.dy + 10);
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
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      selected: isSelected,
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: disableAnimations
                    ? Duration.zero
                    : const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                padding: EdgeInsets.symmetric(
                  horizontal: isSelected ? 16 : 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? activeColor.withValues(alpha: 0.16)
                      : AppColors.transparent,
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
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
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
