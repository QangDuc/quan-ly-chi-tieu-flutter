import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../domain/models/domain_models.dart';
import '../../features/accounts/presentation/accounts_screen.dart';
import '../../features/budgets/presentation/budgets_screen.dart';
import '../../features/categories/presentation/categories_screen.dart';
import '../../features/cloud_sync/presentation/cloud_sync_screen.dart';
import '../../features/overview/presentation/overview_screen.dart';
import '../../features/reports/presentation/reports_screen.dart';
import '../../features/settings/presentation/account_profile_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/transactions/presentation/transaction_form_screen.dart';
import '../../features/transactions/presentation/transactions_screen.dart';
import '../widgets/main_shell_scaffold.dart';

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

CustomTransitionPage<T> _buildSmoothPage<T>({
  required BuildContext context,
  required GoRouterState state,
  required Widget child,
}) {
  final disableAnimations = MediaQuery.disableAnimationsOf(context);
  return CustomTransitionPage<T>(
    key: state.pageKey,
    child: child,
    transitionDuration: disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 240),
    reverseTransitionDuration: disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 200),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (disableAnimations) return child;
      return FadeTransition(
        opacity: CurveTween(curve: Curves.easeOut).animate(animation),
        child: child,
      );
    },
  );
}

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/overview',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return MainShellScaffold(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/overview',
                name: 'overview',
                builder: (context, state) => const OverviewScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/transactions',
                name: 'transactions',
                builder: (context, state) => const TransactionsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/budgets',
                name: 'budgets',
                builder: (context, state) => const BudgetsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/reports',
                name: 'reports',
                builder: (context, state) => const ReportsScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/transactions/add',
        name: 'transaction_add',
        pageBuilder: (context, state) {
          final existing = state.extra is TransactionModel
              ? state.extra as TransactionModel
              : null;
          return _buildSmoothPage(
            context: context,
            state: state,
            child: TransactionFormScreen(existingTransaction: existing),
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/accounts',
        name: 'accounts',
        pageBuilder: (context, state) => _buildSmoothPage(
          context: context,
          state: state,
          child: const AccountsScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/categories',
        name: 'categories',
        pageBuilder: (context, state) => _buildSmoothPage(
          context: context,
          state: state,
          child: const CategoriesScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/settings',
        name: 'settings',
        pageBuilder: (context, state) => _buildSmoothPage(
          context: context,
          state: state,
          child: const SettingsScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/account-profile',
        name: 'account_profile',
        pageBuilder: (context, state) => _buildSmoothPage(
          context: context,
          state: state,
          child: const AccountProfileScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/cloud-sync',
        name: 'cloud_sync',
        pageBuilder: (context, state) => _buildSmoothPage(
          context: context,
          state: state,
          child: const CloudSyncScreen(),
        ),
      ),
    ],
  );
});
