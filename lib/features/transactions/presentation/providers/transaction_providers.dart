import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/providers/database_provider.dart';
import '../../../payments/data/repositories/payment_session_repository.dart';
import '../../data/repositories/transaction_repository.dart';
import '../../domain/entities/transaction_entities.dart';
import '../../domain/services/receipt_service.dart';

final transactionRepositoryProvider = Provider<TransactionRepository>((ref) {
  return TransactionRepository(
    appDatabase: ref.watch(appDatabaseProvider),
    auditLogService: ref.watch(auditLogServiceProvider),
  );
});

final paymentSessionRepositoryProvider = Provider<PaymentSessionRepository>((
  ref,
) {
  return PaymentSessionRepository(
    appDatabase: ref.watch(appDatabaseProvider),
    auditLogService: ref.watch(auditLogServiceProvider),
  );
});

final receiptServiceProvider = Provider<ReceiptService>((ref) {
  return const ReceiptService();
});

class TransactionFilterNotifier extends Notifier<TransactionFilter> {
  @override
  TransactionFilter build() => const TransactionFilter();

  void update(TransactionFilter next) => state = next;
  void reset() => state = const TransactionFilter();
}

final transactionFilterProvider =
    NotifierProvider<TransactionFilterNotifier, TransactionFilter>(
      TransactionFilterNotifier.new,
    );

class PaginatedTransactionsState {
  const PaginatedTransactionsState({
    this.items = const <TransactionEntity>[],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.errorMessage,
  });

  final List<TransactionEntity> items;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final String? errorMessage;
}

class TransactionsListNotifier extends Notifier<PaginatedTransactionsState> {
  static const int _pageSize = 20;

  @override
  PaginatedTransactionsState build() {
    ref.watch(transactionFilterProvider);
    Future<void>.microtask(loadInitial);
    return const PaginatedTransactionsState(isLoading: true);
  }

  Future<void> loadInitial() async {
    state = const PaginatedTransactionsState(isLoading: true);
    try {
      final filter = ref.read(transactionFilterProvider);
      final rows = await ref
          .read(transactionRepositoryProvider)
          .getTransactions(filter: filter, limit: _pageSize, offset: 0);
      if (!ref.mounted) return;
      state = PaginatedTransactionsState(
        items: rows,
        isLoading: false,
        hasMore: rows.length == _pageSize,
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = PaginatedTransactionsState(
        isLoading: false,
        errorMessage: e.toString(),
      );
    }
  }

  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;
    state = PaginatedTransactionsState(
      items: state.items,
      isLoadingMore: true,
      hasMore: state.hasMore,
    );
    try {
      final filter = ref.read(transactionFilterProvider);
      final nextRows = await ref
          .read(transactionRepositoryProvider)
          .getTransactions(
            filter: filter,
            limit: _pageSize,
            offset: state.items.length,
          );
      if (!ref.mounted) return;
      state = PaginatedTransactionsState(
        items: <TransactionEntity>[...state.items, ...nextRows],
        hasMore: nextRows.length == _pageSize,
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = PaginatedTransactionsState(
        items: state.items,
        hasMore: state.hasMore,
        errorMessage: e.toString(),
      );
    }
  }
}

final transactionsListProvider =
    NotifierProvider<TransactionsListNotifier, PaginatedTransactionsState>(
      TransactionsListNotifier.new,
    );

final transactionDetailProvider =
    FutureProvider.family<TransactionDetailEntity?, String>((
      ref,
      transactionId,
    ) async {
      return ref
          .watch(transactionRepositoryProvider)
          .getTransactionDetail(transactionId);
    });
