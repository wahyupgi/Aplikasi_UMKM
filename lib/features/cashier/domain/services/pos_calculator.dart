import '../../../../core/constants/app_constants.dart';
import '../../../../core/exceptions/app_exception.dart';
import '../../../../core/utils/fixed_point_math.dart';
import '../entities/cart_models.dart';

/// Layanan perhitungan murni POS (Kasir): subtotal, diskon, pajak,
/// grand total, HPP, laba kotor, dan uang kembalian tunai.
abstract final class PosCalculator {
  static PosCalculationResult calculate({
    required List<CartItem> items,
    required DiscountType discountType,
    required int discountValue,
    required bool taxEnabled,
    required int taxRateBps,
  }) {
    if (items.isEmpty) {
      throw const ValidationException('Keranjang belanja tidak boleh kosong');
    }

    var subtotal = 0;
    var totalHpp = 0;

    for (final item in items) {
      if (item.quantity <= 0) {
        throw const ValidationException('Quantity produk harus lebih dari nol');
      }
      subtotal += item.product.sellingPrice * item.quantity;
      totalHpp += item.product.hppAmount * item.quantity;
    }

    if (discountValue < 0) {
      throw const ValidationException('Diskon tidak boleh negatif');
    }

    var discountAmount = 0;
    switch (discountType) {
      case DiscountType.none:
        discountAmount = 0;
      case DiscountType.nominal:
        discountAmount = discountValue;
      case DiscountType.percent:
        if (discountValue > AppConstants.basisPointsScale) {
          throw const ValidationException(
            'Diskon persentase tidak boleh melebihi 100%',
          );
        }
        discountAmount = FixedPointMath.calculatePercentageBps(
          baseAmount: subtotal,
          rateBps: discountValue,
        );
    }

    if (discountAmount > subtotal) {
      throw const ValidationException('Diskon tidak boleh melebihi subtotal');
    }

    final netSales = subtotal - discountAmount;
    final taxAmount = taxEnabled
        ? FixedPointMath.calculatePercentageBps(
            baseAmount: netSales,
            rateBps: taxRateBps,
          )
        : 0;
    final grandTotal = netSales + taxAmount;
    if (grandTotal < 0) {
      throw const ValidationException('Total tagihan tidak boleh negatif');
    }

    final grossProfit = netSales - totalHpp;

    return PosCalculationResult(
      subtotal: subtotal,
      discountAmount: discountAmount,
      netSales: netSales,
      taxAmount: taxAmount,
      grandTotal: grandTotal,
      totalHpp: totalHpp,
      grossProfit: grossProfit,
    );
  }

  /// Menghitung kembalian pembayaran tunai dan menolak bila uang diterima kurang.
  static int calculateCashChange({
    required int grandTotal,
    required int amountReceived,
  }) {
    if (amountReceived < grandTotal) {
      throw const ValidationException(
        'Uang diterima kurang dari total tagihan',
      );
    }
    return amountReceived - grandTotal;
  }
}
