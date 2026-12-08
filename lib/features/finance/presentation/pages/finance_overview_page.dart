import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/route_paths.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../shared/widgets/shared_widgets.dart';
import '../providers/finance_providers.dart';

/// Halaman Ringkasan Keuangan & Laba Rugi UMKM.
class FinanceOverviewPage extends ConsumerWidget {
  const FinanceOverviewPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(financePeriodProvider);
    final cashBalanceAsync = ref.watch(cashBalanceProvider);
    final capitalAsync = ref.watch(capitalSummaryProvider);
    final plAsync = ref.watch(selectedPeriodProfitLossProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Keuangan & Laba Rugi')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: AppFinancialSummaryCard(
                  title: 'Saldo Kas Usaha',
                  amount: cashBalanceAsync.value ?? 0,
                  icon: Icons.account_balance_wallet_outlined,
                  onTap: () => context.push(RoutePaths.cashFlow),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppFinancialSummaryCard(
                  title: 'Modal Bersih',
                  amount: capitalAsync.value?.netCapital ?? 0,
                  icon: Icons.savings_outlined,
                  onTap: () => context.push(RoutePaths.capital),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SegmentedButton<FinancePeriod>(
            segments: const <ButtonSegment<FinancePeriod>>[
              ButtonSegment<FinancePeriod>(
                value: FinancePeriod.today,
                label: Text('Hari Ini'),
              ),
              ButtonSegment<FinancePeriod>(
                value: FinancePeriod.thisMonth,
                label: Text('Bulan Ini'),
              ),
              ButtonSegment<FinancePeriod>(
                value: FinancePeriod.allTime,
                label: Text('Semua'),
              ),
            ],
            selected: <FinancePeriod>{period},
            onSelectionChanged: (sel) =>
                ref.read(financePeriodProvider.notifier).setPeriod(sel.first),
          ),
          const SizedBox(height: 14),
          plAsync.when(
            loading: () => const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: AppLoadingState(message: 'Menghitung laba rugi...'),
              ),
            ),
            error: (e, _) => AppErrorState(
              message: e.toString(),
              onRetry: () => ref.invalidate(selectedPeriodProfitLossProvider),
            ),
            data: (pl) => Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Laporan Laba Rugi Aktual',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    _PlRow('Omzet Penjualan', pl.omzet),
                    _PlRow('Diskon Penjualan', -pl.totalDiscount),
                    if (pl.salesReturns > 0)
                      _PlRow('Retur Penjualan', -pl.salesReturns),
                    const Divider(height: 16),
                    _PlRow('Penjualan Bersih', pl.netSales, isBold: true),
                    _PlRow('HPP Produk Terjual', -pl.totalHpp),
                    const Divider(height: 16),
                    _PlRow(
                      'Laba Kotor (${pl.grossProfitMargin.toStringAsFixed(1)}%)',
                      pl.grossProfit,
                      isBold: true,
                    ),
                    if (pl.otherIncome > 0)
                      _PlRow('Pendapatan Lain', pl.otherIncome),
                    _PlRow('Biaya Operasional', -pl.operationalExpenses),
                    if (pl.otherExpenses > 0)
                      _PlRow('Beban Lain', -pl.otherExpenses),
                    const Divider(height: 16),
                    _PlRow(
                      'Laba Bersih (${pl.netProfitMargin.toStringAsFixed(1)}%)',
                      pl.netProfit,
                      isBold: true,
                      highlightColor: pl.netProfit >= 0
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.error,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Pajak dipungut (bukan omzet/laba): ${CurrencyFormatter.format(pl.taxCollected)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Menu Pencatatan Keuangan',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 10),
          _NavTile(
            icon: Icons.savings_outlined,
            title: 'Modal Usaha',
            subtitle: 'Catat modal awal, tambah modal, dan penarikan pemilik',
            onTap: () => context.push(RoutePaths.capital),
          ),
          const SizedBox(height: 8),
          _NavTile(
            icon: Icons.money_off_outlined,
            title: 'Pengeluaran Operasional',
            subtitle:
                'Gas, listrik, sewa, gaji, kemasan & kategori pengeluaran',
            onTap: () => context.push(RoutePaths.expenses),
          ),
          const SizedBox(height: 8),
          _NavTile(
            icon: Icons.add_card_outlined,
            title: 'Pendapatan Lain',
            subtitle: 'Catat pemasukan non-penjualan menu kasir',
            onTap: () => context.push(RoutePaths.otherIncomes),
          ),
          const SizedBox(height: 8),
          _NavTile(
            icon: Icons.swap_vert_outlined,
            title: 'Buku Arus Kas',
            subtitle: 'Pantau arus kas masuk dan keluar aktual',
            onTap: () => context.push(RoutePaths.cashFlow),
          ),
        ],
      ),
    );
  }
}

class _PlRow extends StatelessWidget {
  const _PlRow(
    this.label,
    this.amount, {
    this.isBold = false,
    this.highlightColor,
  });

  final String label;
  final int amount;
  final bool isBold;
  final Color? highlightColor;

  @override
  Widget build(BuildContext context) {
    final style =
        (isBold
                ? Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700)
                : Theme.of(context).textTheme.bodyMedium)
            ?.copyWith(color: highlightColor);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Expanded(child: Text(label, style: style)),
          Text(CurrencyFormatter.format(amount), style: style),
        ],
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
