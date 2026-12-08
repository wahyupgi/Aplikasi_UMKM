import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/constants/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../shared/widgets/shared_widgets.dart';
import '../../../onboarding/presentation/providers/onboarding_providers.dart';
import '../../domain/entities/report_entities.dart';
import '../providers/report_providers.dart';
import '../widgets/report_charts.dart';

/// Halaman Laporan Keuangan, Penjualan, Keuangan/Arus Kas, dan Stok lengkap
/// dengan filter periode, pemisahan mode Aktual/Simulasi, grafik `fl_chart`,
/// serta ekspor ke PDF, Excel, dan CSV.
class ReportsPage extends ConsumerStatefulWidget {
  const ReportsPage({super.key});

  @override
  ConsumerState<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends ConsumerState<ReportsPage> {
  bool _isExporting = false;

  Future<void> _pickCustomDateRange() async {
    final filter = ref.read(reportFilterProvider);
    final initialStart =
        DateTime.tryParse(filter.dateFrom) ??
        DateTime.now().subtract(const Duration(days: 6));
    final initialEnd = DateTime.tryParse(filter.dateTo) ?? DateTime.now();

    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDateRange: DateTimeRange(start: initialStart, end: initialEnd),
      helpText: 'Pilih Rentang Tanggal Laporan',
      saveText: 'Terapkan',
    );
    if (picked != null) {
      ref
          .read(reportFilterProvider.notifier)
          .setCustomRange(picked.start, picked.end);
    }
  }

  Future<void> _showExportSheet(ReportBundle bundle) async {
    await showAppBottomSheet<void>(
      context,
      title: 'Ekspor Laporan (${bundle.periodLabel})',
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                AppStatusIndicator(
                  label: bundle.isSimulation
                      ? 'File ekspor diberi tanda SIMULASI (DEMO).'
                      : 'Laporan Aktual siap diekspor secara offline ke penyimpanan lokal.',
                  tone: bundle.isSimulation
                      ? AppStatusTone.warning
                      : AppStatusTone.info,
                ),
                const SizedBox(height: 12),
                ListTile(
                  leading: const Icon(Icons.picture_as_pdf_outlined),
                  title: const Text('Ekspor PDF (.pdf)'),
                  subtitle: const Text('Cocok untuk dicetak atau dibagikan'),
                  enabled: !_isExporting,
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    await _runExport(ReportExportFormat.pdf, bundle);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.table_chart_outlined),
                  title: const Text('Ekspor Excel (.xlsx)'),
                  subtitle: const Text(
                    'Multi-sheet: Ringkasan, Harian, Produk, Pengeluaran, Stok',
                  ),
                  enabled: !_isExporting,
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    await _runExport(ReportExportFormat.excel, bundle);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: const Text('Ekspor CSV (.csv)'),
                  subtitle: const Text('Format tabel teks universal'),
                  enabled: !_isExporting,
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    await _runExport(ReportExportFormat.csv, bundle);
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _runExport(
    ReportExportFormat format,
    ReportBundle bundle,
  ) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final profile = ref.read(businessProfileProvider).value;
      final service = ref.read(reportExportServiceProvider);
      final file = await service.exportToFile(
        format: format,
        bundle: bundle,
        businessProfile: profile,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Tersimpan: ${file.path}'),
            behavior: SnackBarBehavior.floating,
            action: SnackBarAction(
              label: 'Bagikan',
              onPressed: () {
                service.shareExportedFile(
                  file,
                  label: 'Laporan UsahaFlow (${bundle.periodLabel})',
                );
              },
            ),
          ),
        );
    } catch (e) {
      if (mounted) {
        AppSnackbar.showError(context, 'Gagal mengekspor laporan: $e');
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(reportFilterProvider);
    final bundleAsync = ref.watch(reportBundleProvider);
    final theme = Theme.of(context);

    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(AppStrings.navReports),
          actions: <Widget>[
            IconButton(
              tooltip: 'Muat Ulang Laporan',
              icon: const Icon(Icons.refresh),
              onPressed: () => ref.invalidate(reportBundleProvider),
            ),
            IconButton(
              tooltip: 'Ekspor Laporan',
              icon: _isExporting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.download_outlined),
              onPressed: bundleAsync.value == null || _isExporting
                  ? null
                  : () => _showExportSheet(bundleAsync.value!),
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: <Tab>[
              Tab(text: 'Ringkasan'),
              Tab(text: 'Laba Rugi'),
              Tab(text: 'Penjualan'),
              Tab(text: 'Keuangan'),
              Tab(text: 'Stok'),
            ],
          ),
        ),
        body: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  SegmentedButton<bool>(
                    segments: const <ButtonSegment<bool>>[
                      ButtonSegment<bool>(
                        value: false,
                        label: Text('Laporan Aktual'),
                        icon: Icon(Icons.verified_outlined),
                      ),
                      ButtonSegment<bool>(
                        value: true,
                        label: Text('Laporan Simulasi'),
                        icon: Icon(Icons.science_outlined),
                      ),
                    ],
                    selected: <bool>{filter.isSimulation},
                    onSelectionChanged: (sel) => ref
                        .read(reportFilterProvider.notifier)
                        .setSimulation(sel.first),
                  ),
                  if (filter.isSimulation) ...<Widget>[
                    const SizedBox(height: 8),
                    const AppStatusIndicator(
                      label: 'Mode Simulasi aktif: hanya menampilkan transaksi DEMO & QRIS Simulasi, terpisah dari laporan aktual.',
                      tone: AppStatusTone.warning,
                    ),
                  ],
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <Widget>[
                        _PeriodChip(
                          label: 'Hari Ini',
                          selected: filter.periodType == ReportPeriodType.today,
                          onSelected: () => ref
                              .read(reportFilterProvider.notifier)
                              .setToday(),
                        ),
                        const SizedBox(width: 8),
                        _PeriodChip(
                          label: '7 Hari',
                          selected:
                              filter.periodType == ReportPeriodType.weekly,
                          onSelected: () => ref
                              .read(reportFilterProvider.notifier)
                              .setWeekly(),
                        ),
                        const SizedBox(width: 8),
                        _PeriodChip(
                          label: 'Bulan Ini',
                          selected:
                              filter.periodType == ReportPeriodType.monthly,
                          onSelected: () => ref
                              .read(reportFilterProvider.notifier)
                              .setMonthly(),
                        ),
                        const SizedBox(width: 8),
                        _PeriodChip(
                          label: 'Tahun Ini',
                          selected:
                              filter.periodType == ReportPeriodType.yearly,
                          onSelected: () => ref
                              .read(reportFilterProvider.notifier)
                              .setYearly(),
                        ),
                        const SizedBox(width: 8),
                        _PeriodChip(
                          label: 'Custom',
                          selected:
                              filter.periodType == ReportPeriodType.custom,
                          onSelected: _pickCustomDateRange,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Rentang: ${_formatIsoRange(filter.dateFrom, filter.dateTo)}',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: bundleAsync.when(
                loading: () =>
                    const AppLoadingState(message: 'Menghitung laporan...'),
                error: (e, _) => AppErrorState(
                  message: e.toString(),
                  onRetry: () => ref.invalidate(reportBundleProvider),
                ),
                data: (bundle) => TabBarView(
                  children: <Widget>[
                    _SummaryTab(bundle: bundle),
                    _ProfitLossTab(bundle: bundle),
                    _SalesTab(bundle: bundle),
                    _FinanceTab(bundle: bundle),
                    _StockTab(bundle: bundle),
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

class _PeriodChip extends StatelessWidget {
  const _PeriodChip({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
    );
  }
}

class _SummaryTab extends StatelessWidget {
  const _SummaryTab({required this.bundle});

  final ReportBundle bundle;

  @override
  Widget build(BuildContext context) {
    final pl = bundle.profitLoss;
    final totalExp = pl.operationalExpenses + pl.otherExpenses;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: AppFinancialSummaryCard(
                title: 'Omzet Periode',
                amount: pl.omzet,
                icon: Icons.point_of_sale_outlined,
                subtitle: '${pl.transactionCount} transaksi sukses',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppFinancialSummaryCard(
                title: 'Laba Bersih',
                amount: pl.netProfit,
                icon: Icons.trending_up_outlined,
                subtitle: 'Margin ${pl.netProfitMargin.toStringAsFixed(1)}%',
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: AppFinancialSummaryCard(
                title: 'Total HPP',
                amount: pl.totalHpp,
                icon: Icons.inventory_2_outlined,
                subtitle:
                    'Laba Kotor ${CurrencyFormatter.format(pl.grossProfit)}',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppFinancialSummaryCard(
                title: 'Total Pengeluaran',
                amount: totalExp,
                icon: Icons.money_off_outlined,
                subtitle: '${pl.totalItemsSold} item terjual',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SalesTrendChart(
          points: bundle.dailySeries,
          title: 'Tren Penjualan (${bundle.periodLabel})',
        ),
        const SizedBox(height: 12),
        ProfitComparisonChart(
          omzet: pl.omzet,
          totalHpp: pl.totalHpp,
          grossProfit: pl.grossProfit,
          netProfit: pl.netProfit,
        ),
        const SizedBox(height: 12),
        PaymentMethodPieChart(items: bundle.paymentBreakdown),
      ],
    );
  }
}

class _ProfitLossTab extends StatelessWidget {
  const _ProfitLossTab({required this.bundle});

  final ReportBundle bundle;

  @override
  Widget build(BuildContext context) {
    final pl = bundle.profitLoss;
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Laporan Laba Rugi', style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  bundle.isSimulation
                      ? 'Data Simulasi (tidak mencakup modal/pengeluaran aktual)'
                      : 'Perhitungan akuntansi aktual bebas pajak & pembelian stok ganda',
                  style: theme.textTheme.bodySmall,
                ),
                const Divider(height: 20),
                _ReportRow(
                  label: 'Omzet (Subtotal Penjualan)',
                  amount: pl.omzet,
                ),
                _ReportRow(label: 'Potongan Diskon', amount: -pl.totalDiscount),
                _ReportRow(label: 'Retur Penjualan', amount: -pl.salesReturns),
                const Divider(),
                _ReportRow(
                  label: 'Penjualan Bersih',
                  amount: pl.netSales,
                  isBold: true,
                ),
                _ReportRow(label: 'HPP Produk Terjual', amount: -pl.totalHpp),
                const Divider(),
                _ReportRow(
                  label:
                      'Laba Kotor (${pl.grossProfitMargin.toStringAsFixed(1)}%)',
                  amount: pl.grossProfit,
                  isBold: true,
                  color: pl.grossProfit >= 0
                      ? AppColors.success
                      : AppColors.error,
                ),
                const SizedBox(height: 8),
                _ReportRow(label: 'Pendapatan Lain', amount: pl.otherIncome),
                _ReportRow(
                  label: 'Biaya Operasional',
                  amount: -pl.operationalExpenses,
                ),
                _ReportRow(label: 'Beban Lain', amount: -pl.otherExpenses),
                const Divider(thickness: 1.5),
                _ReportRow(
                  label:
                      'Laba Bersih (${pl.netProfitMargin.toStringAsFixed(1)}%)',
                  amount: pl.netProfit,
                  isBold: true,
                  color: pl.netProfit >= 0
                      ? AppColors.primary
                      : AppColors.error,
                ),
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
                Text(
                  'Informasi Pajak & Volume',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                _ReportRow(
                  label: 'Pajak Pungutan (bukan omzet/laba)',
                  amount: pl.taxCollected,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      const Text('Transaksi Sukses'),
                      Text('${pl.transactionCount}'),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      const Text('Total Item Terjual'),
                      Text('${pl.totalItemsSold}'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SalesTab extends StatelessWidget {
  const _SalesTab({required this.bundle});

  final ReportBundle bundle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        PaymentMethodPieChart(items: bundle.paymentBreakdown),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Produk Terlaris', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                if (bundle.topProducts.isEmpty)
                  const Text('Belum ada produk terjual pada periode ini.')
                else
                  ...bundle.topProducts.map((p) {
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: Text(p.productName),
                      subtitle: Text(
                        '${p.quantitySold} ${p.unit} • HPP ${CurrencyFormatter.format(p.totalHpp)} • Laba ${CurrencyFormatter.format(p.grossProfit)}',
                      ),
                      trailing: Text(
                        CurrencyFormatter.format(p.totalRevenue),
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
                      'Daftar Transaksi (${bundle.transactions.length})',
                      style: theme.textTheme.titleMedium,
                    ),
                    TextButton(
                      onPressed: () => context.push(RoutePaths.transactions),
                      child: const Text('Riwayat Penuh'),
                    ),
                  ],
                ),
                if (bundle.transactions.isEmpty)
                  const Text('Belum ada transaksi pada periode ini.')
                else
                  ...bundle.transactions.take(20).map((txn) {
                    final dt =
                        DateTime.tryParse(txn.createdAt)?.toLocal() ??
                        DateTime.now();
                    final methodLabel =
                        txn.paymentMethod == AppConstants.paymentMethodCash
                        ? 'Cash'
                        : 'QRIS Simulasi';
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      onTap: () => context.push(
                        RoutePaths.transactionDetailPath(txn.id),
                      ),
                      title: Text(txn.transactionNumber),
                      subtitle: Text(
                        '${DateFormatter.formatDateTime(dt)} • $methodLabel • ${txn.paymentStatus}',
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
    );
  }
}

class _FinanceTab extends StatelessWidget {
  const _FinanceTab({required this.bundle});

  final ReportBundle bundle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cap = bundle.capitalSummary;
    final cash = bundle.cashFlowSummary;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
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
                      'Arus Kas Periode',
                      style: theme.textTheme.titleMedium,
                    ),
                    TextButton(
                      onPressed: () => context.push(RoutePaths.cashFlow),
                      child: const Text('Buku Kas'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _ReportRow(label: 'Kas Masuk Periode', amount: cash.totalIn),
                _ReportRow(label: 'Kas Keluar Periode', amount: -cash.totalOut),
                _ReportRow(
                  label: 'Perubahan Kas Bersih',
                  amount: cash.netChange,
                  isBold: true,
                ),
                const Divider(),
                _ReportRow(
                  label: 'Saldo Kas Saat Ini',
                  amount: cash.currentBalance,
                  isBold: true,
                  color: AppColors.primary,
                ),
              ],
            ),
          ),
        ),
        if (!bundle.isSimulation) ...<Widget>[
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
                      Text('Laporan Modal', style: theme.textTheme.titleMedium),
                      TextButton(
                        onPressed: () => context.push(RoutePaths.capital),
                        child: const Text('Kelola Modal'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _ReportRow(
                    label: 'Total Modal Disetor',
                    amount: cap.totalPaidIn,
                  ),
                  _ReportRow(
                    label: 'Total Penarikan Pemilik',
                    amount: -cap.totalWithdrawals,
                  ),
                  const Divider(),
                  _ReportRow(
                    label: 'Modal Bersih',
                    amount: cap.netCapital,
                    isBold: true,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          ExpenseCategoryChart(items: bundle.expenseBreakdown),
        ],
      ],
    );
  }
}

class _StockTab extends StatelessWidget {
  const _StockTab({required this.bundle});

  final ReportBundle bundle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: AppFinancialSummaryCard(
                title: 'Nilai Persediaan',
                amount: bundle.totalInventoryValue,
                icon: Icons.warehouse_outlined,
                subtitle: '${bundle.stockItems.length} item terlacak',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Stok Menipis / Habis',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${bundle.lowStockCount} item',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: bundle.lowStockCount > 0
                              ? AppColors.warning
                              : AppColors.success,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        bundle.lowStockCount > 0
                            ? 'Perlu pembelian / restok'
                            : 'Semua stok dalam batas aman',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text('Daftar Stok Aktif', style: theme.textTheme.titleMedium),
            TextButton(
              onPressed: () => context.push(RoutePaths.inventory),
              child: const Text('Kelola Stok'),
            ),
          ],
        ),
        if (bundle.stockItems.isEmpty)
          const AppEmptyState(
            icon: Icons.inventory_2_outlined,
            title: 'Belum Ada Item Terlacak Stok',
            subtitle:
                'Tambahkan bahan baku atau aktifkan stok langsung pada produk.',
          )
        else
          ...bundle.stockItems.map((item) {
            return Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: item.isOutOfStock
                      ? AppColors.error.withValues(alpha: 0.14)
                      : item.isLowStock
                      ? AppColors.warning.withValues(alpha: 0.14)
                      : AppColors.success.withValues(alpha: 0.14),
                  child: Icon(
                    item.itemType == 'INGREDIENT'
                        ? Icons.kitchen_outlined
                        : Icons.fastfood_outlined,
                    color: item.isOutOfStock
                        ? AppColors.error
                        : item.isLowStock
                        ? AppColors.warning
                        : AppColors.success,
                  ),
                ),
                title: Text(item.name),
                subtitle: Text(
                  '${item.itemType == 'INGREDIENT' ? 'Bahan Baku' : 'Produk Stok Langsung'} • Nilai ${CurrencyFormatter.format(item.inventoryValueRp)}',
                ),
                trailing: AppStatusIndicator(
                  label: item.formattedStock,
                  tone: item.isOutOfStock
                      ? AppStatusTone.error
                      : item.isLowStock
                      ? AppStatusTone.warning
                      : AppStatusTone.success,
                ),
              ),
            );
          }),
      ],
    );
  }
}

class _ReportRow extends StatelessWidget {
  const _ReportRow({
    required this.label,
    required this.amount,
    this.isBold = false,
    this.color,
  });

  final String label;
  final int amount;
  final bool isBold;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final baseStyle = isBold
        ? Theme.of(context).textTheme.titleSmall
        : Theme.of(context).textTheme.bodyMedium;
    final amountStyle = baseStyle?.copyWith(color: color);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Expanded(child: Text(label, style: baseStyle)),
          Text(CurrencyFormatter.format(amount), style: amountStyle),
        ],
      ),
    );
  }
}

String _formatIsoRange(String fromIso, String toIso) {
  final from = DateTime.tryParse(fromIso);
  final to = DateTime.tryParse(toIso);
  if (from == null || to == null) return '$fromIso - $toIso';
  if (fromIso == toIso) return DateFormatter.formatFullDate(from);
  return '${DateFormatter.formatShortDate(from)} - ${DateFormatter.formatShortDate(to)}';
}
