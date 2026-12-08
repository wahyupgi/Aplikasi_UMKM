import 'package:flutter_test/flutter_test.dart';
import 'package:usahaflow/core/constants/app_constants.dart';
import 'package:usahaflow/core/exceptions/app_exception.dart';
import 'package:usahaflow/features/cashier/domain/entities/cart_models.dart';
import 'package:usahaflow/features/cashier/domain/services/pos_calculator.dart';
import 'package:usahaflow/features/products/domain/entities/product_entity.dart';

ProductEntity _sampleProduct({
  required String id,
  required String name,
  required int price,
  required int hpp,
}) {
  return ProductEntity(
    id: id,
    name: name,
    sellingPrice: price,
    hppAmount: hpp,
    hppMethod: AppConstants.hppMethodManual,
    unit: 'porsi',
    stockMode: AppConstants.stockModeNone,
    stockQtyMilli: 0,
    minStockMilli: 0,
    isActive: true,
    isAvailable: true,
    isDemo: false,
    createdAt: '2026-12-08T00:00:00.000Z',
    updatedAt: '2026-12-08T00:00:00.000Z',
  );
}

void main() {
  test(
    'expected result: Bakso Jumbo + Es Teh dengan Pajak 10% & Cash 30.000',
    () {
      final bakso = _sampleProduct(
        id: 'p1',
        name: 'Bakso Jumbo',
        price: 20000,
        hpp: 10000,
      );
      final esTeh = _sampleProduct(
        id: 'p2',
        name: 'Es Teh',
        price: 5000,
        hpp: 2000,
      );

      final calc = PosCalculator.calculate(
        items: <CartItem>[
          CartItem(product: bakso, quantity: 1),
          CartItem(product: esTeh, quantity: 1),
        ],
        discountType: DiscountType.none,
        discountValue: 0,
        taxEnabled: true,
        taxRateBps: 1000, // 10%
      );

      expect(calc.subtotal, 25000);
      expect(calc.discountAmount, 0);
      expect(calc.netSales, 25000);
      expect(calc.taxAmount, 2500);
      expect(calc.grandTotal, 27500);
      expect(calc.totalHpp, 12000);
      expect(calc.grossProfit, 13000);

      final change = PosCalculator.calculateCashChange(
        grandTotal: calc.grandTotal,
        amountReceived: 30000,
      );
      expect(change, 2500);
    },
  );

  test('diskon nominal, diskon persentase, dan pajak nonaktif', () {
    final bakso = _sampleProduct(
      id: 'p1',
      name: 'Bakso Jumbo',
      price: 20000,
      hpp: 10000,
    );

    // Diskon nominal Rp5.000 + Pajak 10% -> NetSales 15.000, Pajak 1.500, Total 16.500
    final nominalResult = PosCalculator.calculate(
      items: <CartItem>[CartItem(product: bakso, quantity: 1)],
      discountType: DiscountType.nominal,
      discountValue: 5000,
      taxEnabled: true,
      taxRateBps: 1000,
    );
    expect(nominalResult.netSales, 15000);
    expect(nominalResult.taxAmount, 1500);
    expect(nominalResult.grandTotal, 16500);
    expect(nominalResult.grossProfit, 5000);

    // Diskon 20% (2000 bps), pajak nonaktif -> NetSales 16.000, Pajak 0, Total 16.000
    final percentResult = PosCalculator.calculate(
      items: <CartItem>[CartItem(product: bakso, quantity: 1)],
      discountType: DiscountType.percent,
      discountValue: 2000,
      taxEnabled: false,
      taxRateBps: 1000,
    );
    expect(percentResult.discountAmount, 4000);
    expect(percentResult.taxAmount, 0);
    expect(percentResult.grandTotal, 16000);
  });

  test(
    'validasi menolak keranjang kosong, diskon > subtotal, dan uang kurang',
    () {
      final bakso = _sampleProduct(
        id: 'p1',
        name: 'Bakso Jumbo',
        price: 20000,
        hpp: 10000,
      );

      expect(
        () => PosCalculator.calculate(
          items: const <CartItem>[],
          discountType: DiscountType.none,
          discountValue: 0,
          taxEnabled: false,
          taxRateBps: 0,
        ),
        throwsA(isA<ValidationException>()),
      );

      expect(
        () => PosCalculator.calculate(
          items: <CartItem>[CartItem(product: bakso, quantity: 1)],
          discountType: DiscountType.nominal,
          discountValue: 25000,
          taxEnabled: false,
          taxRateBps: 0,
        ),
        throwsA(isA<ValidationException>()),
      );

      expect(
        () => PosCalculator.calculateCashChange(
          grandTotal: 27500,
          amountReceived: 20000,
        ),
        throwsA(isA<ValidationException>()),
      );
    },
  );
}
