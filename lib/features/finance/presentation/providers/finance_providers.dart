import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/date_formatter.dart';
import '../../../../shared/providers/database_provider.dart';
import '../../data/repositories/finance_repository.dart';
import '../../domain/entities/finance_entities.dart';

final financeRepositoryProvider = Provider<FinanceRepository>((ref) {
  return FinanceRepository(
    appDatabase: ref.watch(appDatabaseProvider),
    auditLogService: ref.watch(auditLogServiceProvider),
  );
});

enum FinancePeriod { today, thisMonth, allTime }

class _FinancePeriodNotifier extends Notifier<FinancePeriod> {
  @override
  FinancePeriod build() => FinancePeriod.today;
  void setPeriod(FinancePeriod period) => state = period;
}

class _ExpenseCategoryFilterNotifier extends Notifier<String?> {
  @override
  String? build() => null;
  void setCategory(String? id) => state = id;
}

class _CashFlowDirectionFilterNotifier extends Notifier<String?> {
  @override
  String? build() => null;
  void setDirection(String? direction) => state = direction;
}

class _FinanceDataVersionNotifier extends Notifier<int> {
  @override
  int build() => 0;
  void bump() => state++;
}

final financeDataVersionProvider =
    NotifierProvider<_FinanceDataVersionNotifier, int>(
      _FinanceDataVersionNotifier.new,
    );

final financePeriodProvider =
    NotifierProvider<_FinancePeriodNotifier, FinancePeriod>(
      _FinancePeriodNotifier.new,
    );

final expenseCategoryFilterProvider =
    NotifierProvider<_ExpenseCategoryFilterNotifier, String?>(
      _ExpenseCategoryFilterNotifier.new,
    );

final cashFlowDirectionFilterProvider =
    NotifierProvider<_CashFlowDirectionFilterNotifier, String?>(
      _CashFlowDirectionFilterNotifier.new,
    );

final capitalSummaryProvider = FutureProvider<CapitalSummary>((ref) async {
  return ref.watch(financeRepositoryProvider).getCapitalSummary();
});

final capitalMovementsProvider = FutureProvider<List<CapitalMovementEntity>>((
  ref,
) async {
  return ref.watch(financeRepositoryProvider).getCapitalMovements();
});

final expenseCategoriesProvider = FutureProvider<List<ExpenseCategoryEntity>>((
  ref,
) async {
  return ref.watch(financeRepositoryProvider).getExpenseCategories();
});

final expensesProvider = FutureProvider<List<ExpenseEntity>>((ref) async {
  final categoryId = ref.watch(expenseCategoryFilterProvider);
  return ref
      .watch(financeRepositoryProvider)
      .getExpenses(categoryId: categoryId);
});

final otherIncomesProvider = FutureProvider<List<OtherIncomeEntity>>((
  ref,
) async {
  return ref.watch(financeRepositoryProvider).getOtherIncomes();
});

final cashBalanceProvider = FutureProvider<int>((ref) async {
  return ref.watch(financeRepositoryProvider).getCashBalance();
});

final cashFlowSummaryProvider = FutureProvider<CashFlowSummary>((ref) async {
  return ref.watch(financeRepositoryProvider).getCashFlowSummary();
});

final cashMovementsProvider = FutureProvider<List<CashMovementEntity>>((
  ref,
) async {
  final direction = ref.watch(cashFlowDirectionFilterProvider);
  return ref
      .watch(financeRepositoryProvider)
      .getCashMovements(direction: direction);
});

final todayProfitLossProvider = FutureProvider<ProfitLossSummary>((ref) async {
  final today = DateFormatter.toIsoDate(DateTime.now());
  return ref
      .watch(financeRepositoryProvider)
      .getProfitLossSummary(dateFrom: today, dateTo: today);
});

final selectedPeriodProfitLossProvider = FutureProvider<ProfitLossSummary>((
  ref,
) async {
  final period = ref.watch(financePeriodProvider);
  final now = DateTime.now();
  String? from;
  String? to;

  switch (period) {
    case FinancePeriod.today:
      final today = DateFormatter.toIsoDate(now);
      from = today;
      to = today;
    case FinancePeriod.thisMonth:
      final start = DateTime(now.year, now.month, 1);
      final end = DateTime(now.year, now.month + 1, 0);
      from = DateFormatter.toIsoDate(start);
      to = DateFormatter.toIsoDate(end);
    case FinancePeriod.allTime:
      from = null;
      to = null;
  }

  return ref
      .watch(financeRepositoryProvider)
      .getProfitLossSummary(dateFrom: from, dateTo: to);
});

/// Menyegarkan seluruh provider ringkasan keuangan setelah mutasi transaksi/kas.
void invalidateFinanceProviders(WidgetRef ref) {
  ref.invalidate(capitalSummaryProvider);
  ref.invalidate(capitalMovementsProvider);
  ref.invalidate(expenseCategoriesProvider);
  ref.invalidate(expensesProvider);
  ref.invalidate(otherIncomesProvider);
  ref.invalidate(cashBalanceProvider);
  ref.invalidate(cashFlowSummaryProvider);
  ref.invalidate(cashMovementsProvider);
  ref.invalidate(todayProfitLossProvider);
  ref.invalidate(selectedPeriodProfitLossProvider);
  ref.read(financeDataVersionProvider.notifier).bump();
}
