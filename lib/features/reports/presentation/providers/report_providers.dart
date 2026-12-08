import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/date_formatter.dart';
import '../../../../shared/providers/database_provider.dart';
import '../../../finance/presentation/providers/finance_providers.dart';
import '../../data/repositories/report_repository.dart';
import '../../domain/entities/report_entities.dart';
import '../../domain/services/report_export_service.dart';

final reportRepositoryProvider = Provider<ReportRepository>((ref) {
  return ReportRepository(
    appDatabase: ref.watch(appDatabaseProvider),
    financeRepository: ref.watch(financeRepositoryProvider),
  );
});

final reportExportServiceProvider = Provider<ReportExportService>((ref) {
  return const ReportExportService();
});

/// State filter periode dan mode aktual/simulasi pada halaman Laporan.
class ReportFilterState {
  const ReportFilterState({
    required this.periodType,
    required this.dateFrom,
    required this.dateTo,
    required this.isSimulation,
    required this.periodLabel,
  });

  final ReportPeriodType periodType;
  final String dateFrom;
  final String dateTo;
  final bool isSimulation;
  final String periodLabel;

  ReportFilterState copyWith({
    ReportPeriodType? periodType,
    String? dateFrom,
    String? dateTo,
    bool? isSimulation,
    String? periodLabel,
  }) {
    return ReportFilterState(
      periodType: periodType ?? this.periodType,
      dateFrom: dateFrom ?? this.dateFrom,
      dateTo: dateTo ?? this.dateTo,
      isSimulation: isSimulation ?? this.isSimulation,
      periodLabel: periodLabel ?? this.periodLabel,
    );
  }
}

class ReportFilterNotifier extends Notifier<ReportFilterState> {
  @override
  ReportFilterState build() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final sevenDaysAgo = today.subtract(const Duration(days: 6));
    return ReportFilterState(
      periodType: ReportPeriodType.weekly,
      dateFrom: DateFormatter.toIsoDate(sevenDaysAgo),
      dateTo: DateFormatter.toIsoDate(today),
      isSimulation: false,
      periodLabel: '7 Hari Terakhir',
    );
  }

  void setToday() {
    final now = DateTime.now();
    final todayIso = DateFormatter.toIsoDate(now);
    state = state.copyWith(
      periodType: ReportPeriodType.today,
      dateFrom: todayIso,
      dateTo: todayIso,
      periodLabel: 'Hari Ini',
    );
  }

  void setWeekly() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = today.subtract(const Duration(days: 6));
    state = state.copyWith(
      periodType: ReportPeriodType.weekly,
      dateFrom: DateFormatter.toIsoDate(start),
      dateTo: DateFormatter.toIsoDate(today),
      periodLabel: '7 Hari Terakhir',
    );
  }

  void setMonthly() {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, 1);
    final end = DateTime(now.year, now.month + 1, 0);
    state = state.copyWith(
      periodType: ReportPeriodType.monthly,
      dateFrom: DateFormatter.toIsoDate(start),
      dateTo: DateFormatter.toIsoDate(end),
      periodLabel: 'Bulan Ini',
    );
  }

  void setYearly() {
    final now = DateTime.now();
    final start = DateTime(now.year, 1, 1);
    final end = DateTime(now.year, 12, 31);
    state = state.copyWith(
      periodType: ReportPeriodType.yearly,
      dateFrom: DateFormatter.toIsoDate(start),
      dateTo: DateFormatter.toIsoDate(end),
      periodLabel: 'Tahun ${now.year}',
    );
  }

  void setCustomRange(DateTime start, DateTime end) {
    final normalizedStart = start.isBefore(end) ? start : end;
    final normalizedEnd = start.isBefore(end) ? end : start;
    state = state.copyWith(
      periodType: ReportPeriodType.custom,
      dateFrom: DateFormatter.toIsoDate(normalizedStart),
      dateTo: DateFormatter.toIsoDate(normalizedEnd),
      periodLabel:
          '${DateFormatter.formatShortDate(normalizedStart)} - ${DateFormatter.formatShortDate(normalizedEnd)}',
    );
  }

  void setSimulation(bool value) {
    state = state.copyWith(isSimulation: value);
  }
}

final reportFilterProvider =
    NotifierProvider<ReportFilterNotifier, ReportFilterState>(
      ReportFilterNotifier.new,
    );

final dashboardAnalyticsProvider = FutureProvider<DashboardAnalytics>((
  ref,
) async {
  ref.watch(financeDataVersionProvider);
  return ref.watch(reportRepositoryProvider).getDashboardAnalytics();
});

final reportBundleProvider = FutureProvider<ReportBundle>((ref) async {
  ref.watch(financeDataVersionProvider);
  final filter = ref.watch(reportFilterProvider);
  return ref
      .watch(reportRepositoryProvider)
      .getReportBundle(
        dateFrom: filter.dateFrom,
        dateTo: filter.dateTo,
        periodLabel: filter.periodLabel,
        isSimulation: filter.isSimulation,
      );
});
