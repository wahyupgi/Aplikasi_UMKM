import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/utils/currency_formatter.dart';
import '../../../../shared/widgets/shared_widgets.dart';
import '../providers/finance_providers.dart';

/// Halaman Buku Arus Kas Usaha Aktual.
class CashFlowPage extends ConsumerWidget {
  const CashFlowPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaryAsync = ref.watch(cashFlowSummaryProvider);
    final movementsAsync = ref.watch(cashMovementsProvider);
    final directionFilter = ref.watch(cashFlowDirectionFilterProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Arus Kas Usaha')),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.all(16),
            child: summaryAsync.when(
              loading: () => const AppLoadingState(),
              error: (e, _) => AppErrorState(message: e.toString()),
              data: (summary) => Column(
                children: <Widget>[
                  AppFinancialSummaryCard(
                    title: 'Saldo Kas Aktual Saat Ini',
                    amount: summary.currentBalance,
                    icon: Icons.account_balance_wallet_outlined,
                    subtitle:
                        'Masuk ${CurrencyFormatter.format(summary.totalIn)} • Keluar ${CurrencyFormatter.format(summary.totalOut)}',
                  ),
                  const SizedBox(height: 10),
                  SegmentedButton<String?>(
                    segments: const <ButtonSegment<String?>>[
                      ButtonSegment<String?>(value: null, label: Text('Semua')),
                      ButtonSegment<String?>(
                        value: 'IN',
                        label: Text('Kas Masuk'),
                      ),
                      ButtonSegment<String?>(
                        value: 'OUT',
                        label: Text('Kas Keluar'),
                      ),
                    ],
                    selected: <String?>{directionFilter},
                    onSelectionChanged: (sel) => ref
                        .read(cashFlowDirectionFilterProvider.notifier)
                        .setDirection(sel.first),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: movementsAsync.when(
              loading: () => const AppLoadingState(),
              error: (e, _) => AppErrorState(message: e.toString()),
              data: (items) {
                if (items.isEmpty) {
                  return const AppEmptyState(
                    icon: Icons.swap_vert_outlined,
                    title: 'Belum Ada Arus Kas',
                    subtitle: 'Mutasi kas dari modal, penjualan, pengeluaran, dan pembelian akan muncul di sini.',
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return Card(
                      child: ListTile(
                        leading: Icon(
                          item.isIn ? Icons.arrow_downward : Icons.arrow_upward,
                          color: item.isIn
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context).colorScheme.error,
                        ),
                        title: Text(item.description),
                        subtitle: Text(
                          '${item.movementDate} • ${item.sourceType}',
                        ),
                        trailing: Text(
                          '${item.isIn ? '+' : '-'}${CurrencyFormatter.format(item.amount)}',
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                color: item.isIn
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(context).colorScheme.error,
                              ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
