import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/constants/route_paths.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../shared/widgets/shared_widgets.dart';
import '../../../finance/presentation/providers/finance_providers.dart';
import '../../../inventory/presentation/providers/inventory_providers.dart';
import '../../../onboarding/presentation/providers/onboarding_providers.dart';
import '../../../reports/presentation/providers/report_providers.dart';
import '../../../reports/presentation/widgets/report_charts.dart';

/// Halaman Beranda (Dashboard) — menampilkan ringkasan keuangan aktual dari SQLite,
/// grafik penjualan 7 hari terakhir, produk terlaris, transaksi terakhir,
/// peringatan stok menipis, serta tombol aksi cepat.
class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final today = DateFormatter.formatFullDate(DateTime.now());
    final profile = ref.watch(businessProfileProvider).value;
    final cashBalance = ref.watch(cashBalanceProvider).value ?? 0;
    final capitalSummary = ref.watch(capitalSummaryProvider).value;
    final todayPl = ref.watch(todayProfitLossProvider).value;
    final lowStockCount = ref.watch(lowStockAlertCountProvider).value ?? 0;
    final analyticsAsync = ref.watch(dashboardAnalyticsProvider);
    final businessTitle = profile?.businessName ?? AppConstants.appName;
    final totalExpensesToday =
        (todayPl?.operationalExpenses ?? 0) + (todayPl?.otherExpenses ?? 0);

    return Scaffold(
      appBar: AppBar(
        title: Text(businessTitle),
        actions: const <Widget>[
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: AppStatusIndicator(
              label: 'Offline Lokal',
              tone: AppStatusTone.success,
              icon: Icons.offline_pin_outlined,
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          invalidateFinanceProviders(ref);
          ref.invalidate(lowStockAlertCountProvider);
          ref.invalidate(businessProfileProvider);
          ref.invalidate(dashboardAnalyticsProvider);
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            Text(today, style: theme.textTheme.bodySmall),
            const SizedBox(height: 6),
            Text(
              profile != null
                  ? 'Halo, ${profile.ownerName}'
                  : 'Selamat Datang di UsahaFlow',
              style: theme.textTheme.headlineSmall,
            ),
            if (profile != null) ...<Widget>[
              const SizedBox(height: 4),
              Text(profile.businessType, style: theme.textTheme.bodySmall),
            ],
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                Expanded(
                  child: AppFinancialSummaryCard(
                    title: 'Saldo Kas Usaha',
                    amount: cashBalance,
                    icon: Icons.account_balance_wallet_outlined,
                    onTap: () => context.push(RoutePaths.cashFlow),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppFinancialSummaryCard(
                    title: 'Total Modal Disetor',
                    amount: capitalSummary?.totalPaidIn ?? 0,
                    icon: Icons.savings_outlined,
                    subtitle:
                        'Bersih ${CurrencyFormatter.format(capitalSummary?.netCapital ?? 0)}',
                    onTap: () => context.push(RoutePaths.capital),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: AppFinancialSummaryCard(
                    title: 'Omzet Hari Ini',
                    amount: todayPl?.omzet ?? 0,
                    icon: Icons.point_of_sale_outlined,
                    subtitle:
                        '${todayPl?.transactionCount ?? 0} txn • ${todayPl?.totalItemsSold ?? 0} item',
                    onTap: () => context.push(RoutePaths.transactions),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppFinancialSummaryCard(
                    title: 'Laba Bersih Hari Ini',
                    amount: todayPl?.netProfit ?? 0,
                    icon: Icons.trending_up_outlined,
                    subtitle:
                        'Kotor ${CurrencyFormatter.format(todayPl?.grossProfit ?? 0)}',
                    onTap: () => context.push(RoutePaths.finance),
                  ),
                ),
              ],
            ),
            if (lowStockCount > 0) ...<Widget>[
              const SizedBox(height: 12),
              InkWell(
                onTap: () => context.push(RoutePaths.inventory),
                child: AppStatusIndicator(
                  label:
                      'Peringatan: $lowStockCount bahan/produk stoknya menipis atau habis. Ketuk untuk kelola.',
                  tone: AppStatusTone.warning,
                  icon: Icons.warning_amber_outlined,
                ),
              ),
            ],
            const SizedBox(height: 18),
            Text('Aksi Cepat', style: theme.textTheme.titleMedium),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: <Widget>[
                AppPrimaryButton(
                  label: 'Transaksi Baru',
                  icon: Icons.point_of_sale_outlined,
                  fullWidth: false,
                  onPressed: () => context.go(RoutePaths.cashier),
                ),
                AppSecondaryButton(
                  label: 'Tambah Produk',
                  icon: Icons.add_box_outlined,
                  fullWidth: false,
                  onPressed: () => context.push(RoutePaths.productForm),
                ),
                AppSecondaryButton(
                  label: 'Catat Pengeluaran',
                  icon: Icons.money_off_outlined,
                  fullWidth: false,
                  onPressed: () => context.push(RoutePaths.expenses),
                ),
                AppSecondaryButton(
                  label: 'Tambah Modal',
                  icon: Icons.savings_outlined,
                  fullWidth: false,
                  onPressed: () => context.push(RoutePaths.capital),
                ),
                AppSecondaryButton(
                  label: 'Pembelian Bahan',
                  icon: Icons.shopping_bag_outlined,
                  fullWidth: false,
                  onPressed: () => context.push(RoutePaths.purchaseForm),
                ),
                AppSecondaryButton(
                  label: 'Bahan Baku & Stok',
                  icon: Icons.kitchen_outlined,
                  fullWidth: false,
                  onPressed: () => context.push(RoutePaths.inventory),
                ),
                AppSecondaryButton(
                  label: 'Keuangan & Laba Rugi',
                  icon: Icons.account_balance_outlined,
                  fullWidth: false,
                  onPressed: () => context.push(RoutePaths.finance),
                ),
                AppSecondaryButton(
                  label: 'Riwayat Transaksi',
                  icon: Icons.receipt_long_outlined,
                  fullWidth: false,
                  onPressed: () => context.push(RoutePaths.transactions),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    _MiniMetric(
                      label: 'HPP Terjual',
                      value: CurrencyFormatter.format(todayPl?.totalHpp ?? 0),
                    ),
                    _MiniMetric(
                      label: 'Laba Kotor',
                      value: CurrencyFormatter.format(
                        todayPl?.grossProfit ?? 0,
                      ),
                    ),
                    _MiniMetric(
                      label: 'Pengeluaran',
                      value: CurrencyFormatter.format(totalExpensesToday),
                    ),
                    _MiniMetric(
                      label: 'Produk Terjual',
                      value: '${todayPl?.totalItemsSold ?? 0}',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            analyticsAsync.when(
              loading: () => const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Menyiapkan analitik 7 hari terakhir...'),
                ),
              ),
              error: (e, _) => AppErrorState(
                message: e.toString(),
                onRetry: () => ref.invalidate(dashboardAnalyticsProvider),
              ),
              data: (analytics) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  SalesTrendChart(
                    points: analytics.last7DaysSales,
                    title: 'Penjualan 7 Hari Terakhir',
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: <Widget>[
                              Text(
                                'Produk Terlaris',
                                style: theme.textTheme.titleMedium,
                              ),
                              TextButton(
                                onPressed: () => context.go(RoutePaths.reports),
                                child: const Text('Laporan Lengkap'),
                              ),
                            ],
                          ),
                          if (analytics.topProducts.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Text(
                                'Belum ada penjualan aktual.',
                                style: theme.textTheme.bodySmall,
                              ),
                            )
                          else
                            ...analytics.topProducts.map((item) {
                              return ListTile(
                                contentPadding: EdgeInsets.zero,
                                dense: true,
                                leading: CircleAvatar(
                                  radius: 16,
                                  child: Text('${item.quantitySold}'),
                                ),
                                title: Text(item.productName),
                                subtitle: Text(
                                  '${item.quantitySold} ${item.unit} terjual • Laba kotor ${CurrencyFormatter.format(item.grossProfit)}',
                                ),
                                trailing: Text(
                                  CurrencyFormatter.format(item.totalRevenue),
                                  style: theme.textTheme.titleSmall,
                                ),
                              );
                            }),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: <Widget>[
                              Text(
                                'Transaksi Terakhir',
                                style: theme.textTheme.titleMedium,
                              ),
                              TextButton(
                                onPressed: () =>
                                    context.push(RoutePaths.transactions),
                                child: const Text('Lihat Semua'),
                              ),
                            ],
                          ),
                          if (analytics.recentTransactions.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Text(
                                'Belum ada transaksi aktual.',
                                style: theme.textTheme.bodySmall,
                              ),
                            )
                          else
                            ...analytics.recentTransactions.map((txn) {
                              final localDt =
                                  DateTime.tryParse(txn.createdAt)?.toLocal() ??
                                  DateTime.now();
                              return ListTile(
                                contentPadding: EdgeInsets.zero,
                                dense: true,
                                onTap: () => context.push(
                                  RoutePaths.transactionDetailPath(txn.id),
                                ),
                                title: Text(txn.transactionNumber),
                                subtitle: Text(
                                  '${DateFormatter.formatDateTime(localDt)} • ${txn.paymentStatus}',
                                ),
                                trailing: Text(
                                  CurrencyFormatter.format(txn.grandTotal),
                                  style: theme.textTheme.titleSmall,
                                ),
                              );
                            }),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: <Widget>[
                    Icon(Icons.lock_outline, color: theme.colorScheme.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        AppStrings.offlineNotice,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: theme.textTheme.labelSmall),
        const SizedBox(height: 2),
        Text(value, style: theme.textTheme.titleSmall),
      ],
    );
  }
}
