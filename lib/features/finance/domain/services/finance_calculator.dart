import '../../../../core/utils/fixed_point_math.dart';
import '../entities/finance_entities.dart';

/// Layanan kalkulasi akuntansi murni untuk Laba Rugi dan Modal Usaha.
abstract final class FinanceCalculator {
  static ProfitLossSummary calculateProfitLoss({
    required int omzet,
    required int totalDiscount,
    required int salesReturns,
    required int totalHpp,
    required int otherIncome,
    required int operationalExpenses,
    required int otherExpenses,
    int taxCollected = 0,
    int transactionCount = 0,
    int totalItemsSold = 0,
  }) {
    final netSales = omzet - totalDiscount - salesReturns;
    final grossProfit = netSales - totalHpp;
    final netProfit =
        grossProfit + otherIncome - operationalExpenses - otherExpenses;

    final grossMargin = FixedPointMath.calculateMarginPercent(
      profit: grossProfit,
      netSales: netSales,
    );
    final netMargin = FixedPointMath.calculateMarginPercent(
      profit: netProfit,
      netSales: netSales,
    );

    return ProfitLossSummary(
      omzet: omzet,
      totalDiscount: totalDiscount,
      salesReturns: salesReturns,
      netSales: netSales,
      totalHpp: totalHpp,
      grossProfit: grossProfit,
      otherIncome: otherIncome,
      operationalExpenses: operationalExpenses,
      otherExpenses: otherExpenses,
      netProfit: netProfit,
      taxCollected: taxCollected,
      grossProfitMargin: grossMargin,
      netProfitMargin: netMargin,
      transactionCount: transactionCount,
      totalItemsSold: totalItemsSold,
    );
  }

  static CapitalSummary calculateCapitalSummary(
    List<CapitalMovementEntity> movements,
  ) {
    var initial = 0;
    var deposits = 0;
    var withdrawals = 0;

    for (final move in movements) {
      switch (move.movementType) {
        case 'INITIAL':
          initial += move.amount;
        case 'DEPOSIT':
          deposits += move.amount;
        case 'WITHDRAWAL':
          withdrawals += move.amount;
      }
    }

    return CapitalSummary(
      initialCapital: initial,
      totalDeposits: deposits,
      totalWithdrawals: withdrawals,
      netCapital: initial + deposits - withdrawals,
    );
  }
}
