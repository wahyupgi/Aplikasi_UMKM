import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/utils/date_formatter.dart';
import '../../../../shared/widgets/shared_widgets.dart';
import '../providers/inventory_providers.dart';

/// Halaman Riwayat Pergerakan Stok Bahan Baku & Produk Jadi.
class StockMovementsPage extends ConsumerWidget {
  const StockMovementsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filterType = ref.watch(stockMovementTypeFilterProvider);
    final movementsAsync = ref.watch(stockMovementsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Riwayat Pergerakan Stok')),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: SegmentedButton<String?>(
              segments: const <ButtonSegment<String?>>[
                ButtonSegment<String?>(value: null, label: Text('Semua')),
                ButtonSegment<String?>(
                  value: 'INGREDIENT',
                  label: Text('Bahan Baku'),
                ),
                ButtonSegment<String?>(
                  value: 'PRODUCT',
                  label: Text('Produk Jadi'),
                ),
              ],
              selected: <String?>{filterType},
              onSelectionChanged: (sel) => ref
                  .read(stockMovementTypeFilterProvider.notifier)
                  .setType(sel.first),
            ),
          ),
          Expanded(
            child: movementsAsync.when(
              loading: () => const AppLoadingState(),
              error: (e, _) => AppErrorState(message: e.toString()),
              data: (items) {
                if (items.isEmpty) {
                  return const AppEmptyState(
                    icon: Icons.history,
                    title: 'Belum Ada Pergerakan Stok',
                    subtitle: 'Pembelian bahan, penjualan aktual, dan penyesuaian stok akan tercatat di sini.',
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final move = items[index];
                    final createdLocal =
                        DateTime.tryParse(move.createdAt)?.toLocal() ??
                        DateTime.now();

                    return Card(
                      child: ListTile(
                        leading: Icon(
                          move.isAddition
                              ? Icons.arrow_downward
                              : Icons.arrow_upward,
                          color: move.isAddition
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context).colorScheme.error,
                        ),
                        title: Text(move.itemName),
                        subtitle: Text(
                          '${move.movementType} • ${DateFormatter.formatDateTime(createdLocal)}\nSaldo: ${move.formattedBalance}${move.notes != null ? ' • ${move.notes}' : ''}',
                        ),
                        isThreeLine: true,
                        trailing: Text(
                          move.formattedDelta,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                color: move.isAddition
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(context).colorScheme.error,
                                fontWeight: FontWeight.w700,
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
