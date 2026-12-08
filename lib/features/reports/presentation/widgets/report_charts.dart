import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../domain/entities/report_entities.dart';

/// Grafik tren omzet harian menggunakan `fl_chart`.
class SalesTrendChart extends StatelessWidget {
  const SalesTrendChart({
    super.key,
    required this.points,
    this.title = 'Grafik Penjualan',
  });

  final List<DailySalesPoint> points;
  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final visiblePoints = points.length > 14
        ? points.sublist(points.length - 14)
        : points;
    final maxOmzet = visiblePoints.fold<int>(
      0,
      (prev, e) => math.max(prev, e.omzet),
    );
    final maxY = maxOmzet <= 0 ? 10000.0 : (maxOmzet * 1.25);
    final gridInterval = maxY / 4;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            if (visiblePoints.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(
                  child: Text('Belum ada data penjualan pada periode ini.'),
                ),
              )
            else
              SizedBox(
                height: 200,
                child: BarChart(
                  BarChartData(
                    maxY: maxY,
                    minY: 0,
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      horizontalInterval: gridInterval,
                    ),
                    borderData: FlBorderData(show: false),
                    barTouchData: BarTouchData(
                      touchTooltipData: BarTouchTooltipData(
                        getTooltipItem: (group, groupIndex, rod, rodIndex) {
                          final pt = visiblePoints[group.x];
                          return BarTooltipItem(
                            '${_shortDateLabel(pt.dateIso)}\n${CurrencyFormatter.format(pt.omzet)}',
                            const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          );
                        },
                      ),
                    ),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 48,
                          interval: gridInterval,
                          getTitlesWidget: (value, meta) => Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Text(
                              _compactRupiah(value.round()),
                              style: theme.textTheme.labelSmall,
                              textAlign: TextAlign.right,
                            ),
                          ),
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 28,
                          getTitlesWidget: (value, meta) {
                            final idx = value.toInt();
                            if (idx < 0 || idx >= visiblePoints.length) {
                              return const SizedBox.shrink();
                            }
                            if (visiblePoints.length > 8 &&
                                idx.isOdd &&
                                idx != visiblePoints.length - 1) {
                              return const SizedBox.shrink();
                            }
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                _shortDateLabel(visiblePoints[idx].dateIso),
                                style: theme.textTheme.labelSmall,
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    barGroups: List<BarChartGroupData>.generate(
                      visiblePoints.length,
                      (index) {
                        final point = visiblePoints[index];
                        return BarChartGroupData(
                          x: index,
                          barRods: <BarChartRodData>[
                            BarChartRodData(
                              toY: point.omzet.toDouble(),
                              color: theme.colorScheme.primary,
                              width: visiblePoints.length > 10 ? 12 : 18,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(6),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Grafik perbandingan Omzet, HPP, Laba Kotor, dan Laba Bersih.
class ProfitComparisonChart extends StatelessWidget {
  const ProfitComparisonChart({
    super.key,
    required this.omzet,
    required this.totalHpp,
    required this.grossProfit,
    required this.netProfit,
  });

  final int omzet;
  final int totalHpp;
  final int grossProfit;
  final int netProfit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entries = <(String, int, Color)>[
      ('Omzet', omzet, AppColors.primary),
      ('HPP', totalHpp, AppColors.secondary),
      ('Laba Kotor', grossProfit, AppColors.info),
      (
        'Laba Bersih',
        netProfit,
        netProfit >= 0 ? AppColors.success : AppColors.error,
      ),
    ];

    final maxVal = entries.fold<int>(
      0,
      (prev, e) => math.max(prev, e.$2.abs()),
    );
    final minVal = entries.fold<int>(0, (prev, e) => math.min(prev, e.$2));
    final maxY = maxVal <= 0 ? 10000.0 : maxVal * 1.25;
    final minY = minVal < 0 ? minVal * 1.25 : 0.0;
    final span = (maxY - minY).abs();
    final interval = span <= 0 ? 2500.0 : span / 4;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Perbandingan Omzet, HPP & Laba',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 200,
              child: BarChart(
                BarChartData(
                  maxY: maxY,
                  minY: minY,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: interval,
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 48,
                        interval: interval,
                        getTitlesWidget: (value, meta) => Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Text(
                            _compactRupiah(value.round()),
                            style: theme.textTheme.labelSmall,
                            textAlign: TextAlign.right,
                          ),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        getTitlesWidget: (value, meta) {
                          final idx = value.toInt();
                          if (idx < 0 || idx >= entries.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              entries[idx].$1,
                              style: theme.textTheme.labelSmall,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: List<BarChartGroupData>.generate(entries.length, (
                    idx,
                  ) {
                    final item = entries[idx];
                    return BarChartGroupData(
                      x: idx,
                      barRods: <BarChartRodData>[
                        BarChartRodData(
                          toY: item.$2.toDouble(),
                          color: item.$3,
                          width: 24,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ],
                    );
                  }),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pie chart distribusi metode pembayaran.
class PaymentMethodPieChart extends StatelessWidget {
  const PaymentMethodPieChart({super.key, required this.items});

  final List<PaymentMethodBreakdown> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = items.fold<int>(0, (sum, e) => sum + e.totalAmount);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Distribusi Metode Pembayaran',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            if (items.isEmpty || total <= 0)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: Text('Belum ada transaksi pada periode ini.'),
                ),
              )
            else
              Row(
                children: <Widget>[
                  SizedBox(
                    width: 130,
                    height: 130,
                    child: PieChart(
                      PieChartData(
                        centerSpaceRadius: 28,
                        sectionsSpace: 3,
                        sections: items.map((e) {
                          final isCash =
                              e.paymentMethod == AppConstants.paymentMethodCash;
                          final pct = (e.totalAmount / total) * 100;
                          return PieChartSectionData(
                            value: e.totalAmount.toDouble(),
                            title: '${pct.round()}%',
                            radius: 42,
                            color: isCash ? AppColors.primary : AppColors.info,
                            titleStyle: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: items.map((e) {
                        final isCash =
                            e.paymentMethod == AppConstants.paymentMethodCash;
                        final label = isCash ? 'Tunai (Cash)' : 'QRIS Simulasi';
                        final color = isCash
                            ? AppColors.primary
                            : AppColors.info;
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: <Widget>[
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      label,
                                      style: theme.textTheme.labelMedium,
                                    ),
                                    Text(
                                      '${e.transactionCount} txn • ${CurrencyFormatter.format(e.totalAmount)}',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Visualisasi grafik dan rincian pengeluaran per kategori.
class ExpenseCategoryChart extends StatelessWidget {
  const ExpenseCategoryChart({super.key, required this.items});

  final List<ExpenseCategoryBreakdown> items;

  static const List<Color> _palette = <Color>[
    AppColors.error,
    AppColors.warning,
    AppColors.info,
    AppColors.primary,
    AppColors.secondary,
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = items.fold<int>(0, (sum, e) => sum + e.totalAmount);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Grafik Pengeluaran per Kategori',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            if (items.isEmpty || total <= 0)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: Text('Belum ada pengeluaran pada periode ini.'),
                ),
              )
            else ...<Widget>[
              Center(
                child: SizedBox(
                  height: 150,
                  width: 150,
                  child: PieChart(
                    PieChartData(
                      centerSpaceRadius: 30,
                      sectionsSpace: 2,
                      sections: List<PieChartSectionData>.generate(
                        items.length,
                        (idx) {
                          final item = items[idx];
                          final pct = (item.totalAmount / total) * 100;
                          return PieChartSectionData(
                            value: item.totalAmount.toDouble(),
                            title: pct >= 8 ? '${pct.round()}%' : '',
                            radius: 44,
                            color: _palette[idx % _palette.length],
                            titleStyle: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              ...List<Widget>.generate(items.length, (idx) {
                final item = items[idx];
                final ratio = total > 0 ? item.totalAmount / total : 0.0;
                final color = _palette[idx % _palette.length];
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              '${item.categoryName} (${item.entryCount})',
                              style: theme.textTheme.bodyMedium,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            CurrencyFormatter.format(item.totalAmount),
                            style: theme.textTheme.titleSmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: ratio.clamp(0.0, 1.0),
                          minHeight: 6,
                          backgroundColor: color.withValues(alpha: 0.12),
                          valueColor: AlwaysStoppedAnimation<Color>(color),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }
}

String _shortDateLabel(String isoDate) {
  final parts = isoDate.split('-');
  if (parts.length == 3) {
    return '${parts[2]}/${parts[1]}';
  }
  return isoDate;
}

String _compactRupiah(int value) {
  final absVal = value.abs();
  final sign = value < 0 ? '-' : '';
  if (absVal >= 1000000) {
    final jt = absVal / 1000000;
    return '$sign${jt.toStringAsFixed(jt >= 10 ? 0 : 1)}jt';
  }
  if (absVal >= 1000) {
    final rb = absVal / 1000;
    return '$sign${rb.round()}rb';
  }
  return '$value';
}
