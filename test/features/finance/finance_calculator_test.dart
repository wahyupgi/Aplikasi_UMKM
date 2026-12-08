import 'package:flutter_test/flutter_test.dart';
import 'package:usahaflow/features/finance/domain/entities/finance_entities.dart';
import 'package:usahaflow/features/finance/domain/services/finance_calculator.dart';

void main() {
  test('expected result: perhitungan laba kotor, laba bersih, dan margin', () {
    // Contoh spesifikasi Bagian 12:
    // Penjualan Bersih = 1.500.000, HPP = 750.000 -> Laba Kotor = 750.000 (50%)
    // Biaya Operasional = 200.000 -> Laba Bersih = 550.000
    final summary = FinanceCalculator.calculateProfitLoss(
      omzet: 1500000,
      totalDiscount: 0,
      salesReturns: 0,
      totalHpp: 750000,
      otherIncome: 0,
      operationalExpenses: 200000,
      otherExpenses: 0,
    );

    expect(summary.netSales, 1500000);
    expect(summary.grossProfit, 750000);
    expect(summary.netProfit, 550000);
    expect(summary.grossProfitMargin, 50.0);
    expect(summary.netProfitMargin, closeTo(36.6667, 0.001));
  });

  test(
    'penjualan bersih nol menghasilkan margin 0% tanpa division by zero',
    () {
      final summary = FinanceCalculator.calculateProfitLoss(
        omzet: 0,
        totalDiscount: 0,
        salesReturns: 0,
        totalHpp: 0,
        otherIncome: 0,
        operationalExpenses: 50000,
        otherExpenses: 0,
      );

      expect(summary.netSales, 0);
      expect(summary.netProfit, -50000);
      expect(summary.grossProfitMargin, 0.0);
      expect(summary.netProfitMargin, 0.0);
    },
  );

  test('calculateCapitalSummary menghitung modal bersih dengan benar', () {
    const now = '2026-12-08T00:00:00.000Z';
    final summary = FinanceCalculator.calculateCapitalSummary(
      const <CapitalMovementEntity>[
        CapitalMovementEntity(
          id: '1',
          movementType: 'INITIAL',
          movementDate: '2026-12-01',
          amount: 1000000,
          createdAt: now,
          updatedAt: now,
        ),
        CapitalMovementEntity(
          id: '2',
          movementType: 'DEPOSIT',
          movementDate: '2026-12-05',
          amount: 500000,
          createdAt: now,
          updatedAt: now,
        ),
        CapitalMovementEntity(
          id: '3',
          movementType: 'WITHDRAWAL',
          movementDate: '2026-12-07',
          amount: 300000,
          createdAt: now,
          updatedAt: now,
        ),
      ],
    );

    expect(summary.initialCapital, 1000000);
    expect(summary.totalDeposits, 500000);
    expect(summary.totalWithdrawals, 300000);
    expect(summary.totalPaidIn, 1500000);
    expect(summary.netCapital, 1200000);
  });
}
