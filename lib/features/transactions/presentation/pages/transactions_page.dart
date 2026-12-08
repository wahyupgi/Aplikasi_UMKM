import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/route_paths.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../shared/widgets/shared_widgets.dart';
import '../../domain/entities/transaction_entities.dart';
import '../providers/transaction_providers.dart';

/// Halaman Riwayat Transaksi dengan pencarian, filter, dan pagination.
class TransactionsPage extends ConsumerStatefulWidget {
  const TransactionsPage({super.key});

  @override
  ConsumerState<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends ConsumerState<TransactionsPage> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _pickDateRange(TransactionFilter currentFilter) async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 1, 12, 31),
      helpText: 'Pilih Rentang Tanggal',
      cancelText: 'Batal',
      confirmText: 'Terapkan',
    );
    if (range == null || !mounted) return;
    ref
        .read(transactionFilterProvider.notifier)
        .update(
          currentFilter.copyWith(
            dateFrom: DateFormatter.toIsoDate(range.start),
            dateTo: DateFormatter.toIsoDate(range.end),
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(transactionFilterProvider);
    final listState = ref.watch(transactionsListProvider);
    final todayIso = DateFormatter.toIsoDate(DateTime.now());

    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat Transaksi'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Filter Rentang Tanggal',
            icon: const Icon(Icons.date_range_outlined),
            onPressed: () => _pickDateRange(filter),
          ),
          if (filter.dateFrom != null ||
              filter.paymentMethod != null ||
              filter.paymentStatus != null ||
              filter.simulationFilter != SimulationFilter.all ||
              filter.searchQuery.isNotEmpty)
            IconButton(
              tooltip: 'Reset Filter',
              icon: const Icon(Icons.filter_alt_off_outlined),
              onPressed: () {
                _searchController.clear();
                ref.read(transactionFilterProvider.notifier).reset();
              },
            ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: AppTextField(
              controller: _searchController,
              label: 'Cari nomor transaksi',
              hintText: 'Contoh: TRX-20261208-0001',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        ref
                            .read(transactionFilterProvider.notifier)
                            .update(filter.copyWith(searchQuery: ''));
                        setState(() {});
                      },
                    )
                  : null,
              onChanged: (value) {
                ref
                    .read(transactionFilterProvider.notifier)
                    .update(filter.copyWith(searchQuery: value));
                setState(() {});
              },
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: const Text('Hari Ini'),
                    selected:
                        filter.dateFrom == todayIso &&
                        filter.dateTo == todayIso,
                    onSelected: (selected) {
                      ref
                          .read(transactionFilterProvider.notifier)
                          .update(
                            selected
                                ? filter.copyWith(
                                    dateFrom: todayIso,
                                    dateTo: todayIso,
                                  )
                                : filter.copyWith(
                                    clearDateFrom: true,
                                    clearDateTo: true,
                                  ),
                          );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: const Text('Aktual'),
                    selected:
                        filter.simulationFilter == SimulationFilter.realOnly,
                    onSelected: (selected) {
                      ref
                          .read(transactionFilterProvider.notifier)
                          .update(
                            filter.copyWith(
                              simulationFilter: selected
                                  ? SimulationFilter.realOnly
                                  : SimulationFilter.all,
                            ),
                          );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: const Text('Simulasi'),
                    selected:
                        filter.simulationFilter ==
                        SimulationFilter.simulationOnly,
                    onSelected: (selected) {
                      ref
                          .read(transactionFilterProvider.notifier)
                          .update(
                            filter.copyWith(
                              simulationFilter: selected
                                  ? SimulationFilter.simulationOnly
                                  : SimulationFilter.all,
                            ),
                          );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: const Text('Cash'),
                    selected:
                        filter.paymentMethod == AppConstants.paymentMethodCash,
                    onSelected: (selected) {
                      ref
                          .read(transactionFilterProvider.notifier)
                          .update(
                            selected
                                ? filter.copyWith(
                                    paymentMethod:
                                        AppConstants.paymentMethodCash,
                                  )
                                : filter.copyWith(clearPaymentMethod: true),
                          );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: const Text('QRIS Simulasi'),
                    selected:
                        filter.paymentMethod ==
                        AppConstants.paymentMethodQrisSimulation,
                    onSelected: (selected) {
                      ref
                          .read(transactionFilterProvider.notifier)
                          .update(
                            selected
                                ? filter.copyWith(
                                    paymentMethod: AppConstants
                                        .paymentMethodQrisSimulation,
                                  )
                                : filter.copyWith(clearPaymentMethod: true),
                          );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: const Text('Void'),
                    selected: filter.paymentStatus == AppConstants.statusVoided,
                    onSelected: (selected) {
                      ref
                          .read(transactionFilterProvider.notifier)
                          .update(
                            selected
                                ? filter.copyWith(
                                    paymentStatus: AppConstants.statusVoided,
                                  )
                                : filter.copyWith(clearPaymentStatus: true),
                          );
                    },
                  ),
                ),
                FilterChip(
                  label: const Text('Retur'),
                  selected: filter.paymentStatus == AppConstants.statusReturned,
                  onSelected: (selected) {
                    ref
                        .read(transactionFilterProvider.notifier)
                        .update(
                          selected
                              ? filter.copyWith(
                                  paymentStatus: AppConstants.statusReturned,
                                )
                              : filter.copyWith(clearPaymentStatus: true),
                        );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: listState.isLoading
                ? const AppLoadingState()
                : listState.errorMessage != null
                ? AppErrorState(
                    message: listState.errorMessage!,
                    onRetry: () => ref
                        .read(transactionsListProvider.notifier)
                        .loadInitial(),
                  )
                : listState.items.isEmpty
                ? const AppEmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: 'Belum Ada Transaksi',
                    subtitle: 'Transaksi yang selesai di Kasir akan tercatat di sini.',
                  )
                : RefreshIndicator(
                    onRefresh: () => ref
                        .read(transactionsListProvider.notifier)
                        .loadInitial(),
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      itemCount:
                          listState.items.length + (listState.hasMore ? 1 : 0),
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        if (index == listState.items.length) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: AppSecondaryButton(
                              label: listState.isLoadingMore
                                  ? 'Memuat...'
                                  : 'Muat Lebih Banyak',
                              onPressed: listState.isLoadingMore
                                  ? null
                                  : () => ref
                                        .read(transactionsListProvider.notifier)
                                        .loadMore(),
                            ),
                          );
                        }

                        final txn = listState.items[index];
                        final createdLocal =
                            DateTime.tryParse(txn.createdAt)?.toLocal() ??
                            DateTime.now();

                        return Card(
                          child: ListTile(
                            onTap: () => context.push(
                              RoutePaths.transactionDetailPath(txn.id),
                            ),
                            title: Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    txn.transactionNumber,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall,
                                  ),
                                ),
                                Text(
                                  CurrencyFormatter.format(txn.grandTotal),
                                  style: Theme.of(context).textTheme.titleSmall
                                      ?.copyWith(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                              ],
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: <Widget>[
                                  Text(
                                    DateFormatter.formatDateTime(createdLocal),
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                                  AppStatusIndicator(
                                    label:
                                        txn.paymentMethod ==
                                            AppConstants.paymentMethodCash
                                        ? 'CASH'
                                        : 'QRIS SIMULASI',
                                    tone: AppStatusTone.info,
                                  ),
                                  if (txn.isSimulation)
                                    const AppStatusIndicator(
                                      label: 'SIMULASI',
                                      tone: AppStatusTone.simulation,
                                    ),
                                  if (txn.paymentStatus !=
                                      AppConstants.statusPaid)
                                    AppStatusIndicator(
                                      label: txn.paymentStatus,
                                      tone: AppStatusTone.error,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
