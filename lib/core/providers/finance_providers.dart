import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/drift_finance_repository.dart';
import '../../domain/models/domain_models.dart';
import '../../domain/services/finance_calculator.dart';

final activeAccountsStreamProvider = StreamProvider<List<AccountModel>>((ref) {
  final repo = ref.watch(financeRepositoryProvider);
  return repo.watchActiveAccounts();
});

final archivedAccountsStreamProvider = StreamProvider<List<AccountModel>>((
  ref,
) {
  final repo = ref.watch(financeRepositoryProvider);
  return repo.watchArchivedAccounts();
});

final activeCategoriesStreamProvider = StreamProvider<List<CategoryModel>>((
  ref,
) {
  final repo = ref.watch(financeRepositoryProvider);
  return repo.watchActiveCategories();
});

final archivedCategoriesStreamProvider = StreamProvider<List<CategoryModel>>((
  ref,
) {
  final repo = ref.watch(financeRepositoryProvider);
  return repo.watchArchivedCategories();
});

final activeTransactionsStreamProvider = StreamProvider<List<TransactionModel>>(
  (ref) {
    final repo = ref.watch(financeRepositoryProvider);
    return repo.watchActiveTransactions();
  },
);

final activeRecurringRulesStreamProvider =
    StreamProvider<List<RecurringRuleModel>>((ref) {
      final repo = ref.watch(financeRepositoryProvider);
      return repo.watchActiveRecurringRules();
    });

/// Ngày tham chiếu hiện tại (mặc định là DateTime.now(), có thể override trong test)
final currentReferenceDateProvider = Provider<DateTime>((ref) {
  return DateTime.now();
});

/// Stream ngân sách theo (month, year)
final budgetsByMonthStreamProvider =
    StreamProvider.family<List<BudgetModel>, ({int month, int year})>((
      ref,
      period,
    ) {
      final repo = ref.watch(financeRepositoryProvider);
      return repo.watchBudgetsByMonth(period.month, period.year);
    });

/// Tính số dư của từng ví và tổng tài sản từ bộ hàm thuần FinanceCalculator
final accountsWithBalanceProvider =
    Provider<
      AsyncValue<
        ({int totalBalance, List<({AccountModel account, int balance})> items})
      >
    >((ref) {
      final accountsAsync = ref.watch(activeAccountsStreamProvider);
      final transactionsAsync = ref.watch(activeTransactionsStreamProvider);

      if (accountsAsync.isLoading || transactionsAsync.isLoading) {
        return const AsyncValue.loading();
      }
      if (accountsAsync.hasError) {
        return AsyncValue.error(
          accountsAsync.error!,
          accountsAsync.stackTrace!,
        );
      }
      if (transactionsAsync.hasError) {
        return AsyncValue.error(
          transactionsAsync.error!,
          transactionsAsync.stackTrace!,
        );
      }

      final accounts = accountsAsync.value ?? const <AccountModel>[];
      final transactions =
          transactionsAsync.value ?? const <TransactionModel>[];

      final totalBalance = FinanceCalculator.calculateTotalBalance(
        accounts: accounts,
        transactions: transactions,
      );

      final items = accounts
          .map(
            (acc) => (
              account: acc,
              balance: FinanceCalculator.calculateAccountBalance(
                account: acc,
                transactions: transactions,
              ),
            ),
          )
          .toList();

      return AsyncValue.data((totalBalance: totalBalance, items: items));
    });
