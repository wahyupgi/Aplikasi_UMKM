import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:usahaflow/core/utils/currency_formatter.dart';
import 'package:usahaflow/core/utils/date_formatter.dart';
import 'package:usahaflow/core/utils/fixed_point_math.dart';
import 'package:usahaflow/core/utils/id_generator.dart';
import 'package:usahaflow/core/utils/validators.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  group('CurrencyFormatter', () {
    test('memformat dan mem-parse Rupiah dengan pemisah titik Indonesia', () {
      expect(CurrencyFormatter.format(0), 'Rp0');
      expect(CurrencyFormatter.format(20000), 'Rp20.000');
      expect(CurrencyFormatter.format(1500000), 'Rp1.500.000');
      expect(CurrencyFormatter.format(-2500), '-Rp2.500');
      expect(CurrencyFormatter.format(25000, withPrefix: false), '25.000');

      expect(CurrencyFormatter.parse('Rp20.000'), 20000);
      expect(CurrencyFormatter.parse('25.000'), 25000);
      expect(CurrencyFormatter.parse('-Rp5.000'), -5000);
      expect(CurrencyFormatter.parse(''), 0);
    });
  });

  group('DateFormatter', () {
    test('memformat tanggal dan waktu Indonesia dengan benar', () {
      final date = DateTime(2026, 12, 8, 10, 30);
      expect(DateFormatter.formatFullDate(date), '08 Desember 2026');
      expect(DateFormatter.formatDateTime(date), '08 Desember 2026 | 10:30');
      expect(DateFormatter.toIsoDate(date), '2026-12-08');
    });
  });

  group('FixedPointMath', () {
    test('konversi satuan bahan baku konsisten ke satuan dasar', () {
      // 1.5 kg = 1500 g -> dalam milli: 1500 -> 1.500.000 milli g
      final qtyGramMilli = FixedPointMath.convertToBaseMilli(
        inputQuantityMilli: FixedPointMath.toMilli(1.5),
        inputUnit: 'kg',
      );
      expect(qtyGramMilli, 1500000);

      // 0.25 l = 250 ml -> dalam milli: 250 -> 250.000 milli ml
      final qtyMlMilli = FixedPointMath.convertToBaseMilli(
        inputQuantityMilli: FixedPointMath.toMilli(0.25),
        inputUnit: 'l',
      );
      expect(qtyMlMilli, 250000);
    });

    test('menghitung HPP resep Bakso Jumbo secara akurat', () {
      // Contoh spesifikasi: 5000 + 2000 + 1000 + 1500 + 500 = Rp10.000
      final baksoJumboCost = FixedPointMath.calculateLineCostRp(
        quantityBaseMilli: FixedPointMath.toMilli(1),
        unitCostMilli: 5000 * FixedPointMath.scale,
      );
      final baksoKecilCost = FixedPointMath.calculateLineCostRp(
        quantityBaseMilli: FixedPointMath.toMilli(2),
        unitCostMilli: 1000 * FixedPointMath.scale,
      );
      final mieCost = FixedPointMath.calculateLineCostRp(
        quantityBaseMilli: FixedPointMath.toMilli(50), // 50g
        unitCostMilli: 20 * FixedPointMath.scale, // Rp20/g
      );
      final kuahCost = FixedPointMath.calculateLineCostRp(
        quantityBaseMilli: FixedPointMath.toMilli(1),
        unitCostMilli: 1500 * FixedPointMath.scale,
      );
      final sayurCost = FixedPointMath.calculateLineCostRp(
        quantityBaseMilli: FixedPointMath.toMilli(1),
        unitCostMilli: 500 * FixedPointMath.scale,
      );

      final totalHpp =
          baksoJumboCost + baksoKecilCost + mieCost + kuahCost + sayurCost;
      expect(totalHpp, 10000);
    });

    test('menghitung Weighted Average Cost (WAC) bahan baku', () {
      // Stok awal: 1000 g @ Rp100/g (100.000 milli Rp/g) = nilai Rp100.000
      // Pembelian baru: 1 kg (1000 g) seharga Rp140.000
      // Total stok: 2000 g, total nilai: Rp240.000 -> rata-rata baru = Rp120/g
      final newAvgCostMilli = FixedPointMath.calculateWeightedAverageCostMilli(
        currentStockMilli: FixedPointMath.toMilli(1000),
        currentAvgCostMilli: 100 * FixedPointMath.scale,
        addedBaseQuantityMilli: FixedPointMath.convertToBaseMilli(
          inputQuantityMilli: FixedPointMath.toMilli(1),
          inputUnit: 'kg',
        ),
        totalPurchaseCostRp: 140000,
      );
      expect(newAvgCostMilli, 120 * FixedPointMath.scale);
    });

    test('menghitung pajak 10% dan margin aman terhadap pembagian nol', () {
      final tax = FixedPointMath.calculatePercentageBps(
        baseAmount: 25000,
        rateBps: 1000,
      );
      expect(tax, 2500);
      expect(
        FixedPointMath.calculateMarginPercent(profit: 0, netSales: 0),
        0.0,
      );
      expect(
        FixedPointMath.calculateMarginPercent(
          profit: 750000,
          netSales: 1500000,
        ),
        50.0,
      );
    });
  });

  group('IdGenerator & Validators', () {
    test('format nomor transaksi & validasi PIN 6 digit', () {
      final date = DateTime(2026, 12, 8);
      expect(
        IdGenerator.formatTransactionNumber(date: date, sequence: 1),
        'TRX-20261208-0001',
      );
      expect(
        IdGenerator.formatTransactionNumber(
          date: date,
          sequence: 7,
          isSimulation: true,
        ),
        'SIM-20261208-0007',
      );
      expect(Validators.sixDigitPin('123456'), isNull);
      expect(Validators.sixDigitPin('12345'), isNotNull);
      expect(Validators.sixDigitPin('12ab56'), isNotNull);
      expect(
        Validators.isValidDiscount(subtotal: 25000, discount: 30000),
        isFalse,
      );
    });
  });
}
