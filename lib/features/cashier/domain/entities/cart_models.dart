import '../../../products/domain/entities/product_entity.dart';

/// Jenis diskon pada transaksi kasir.
enum DiscountType {
  none('NONE'),
  nominal('NOMINAL'),
  percent('PERCENT');

  const DiscountType(this.dbValue);
  final String dbValue;

  static DiscountType fromDb(String? value) {
    switch (value) {
      case 'NOMINAL':
        return DiscountType.nominal;
      case 'PERCENT':
        return DiscountType.percent;
      default:
        return DiscountType.none;
    }
  }
}

/// Item di dalam keranjang kasir.
class CartItem {
  const CartItem({required this.product, required this.quantity});

  final ProductEntity product;
  final int quantity;

  int get lineSubtotal => product.sellingPrice * quantity;
  int get lineHpp => product.hppAmount * quantity;

  CartItem copyWith({ProductEntity? product, int? quantity}) {
    return CartItem(
      product: product ?? this.product,
      quantity: quantity ?? this.quantity,
    );
  }
}

/// Konfigurasi pajak dan mode transaksi yang sedang aktif di Kasir.
class PosConfig {
  const PosConfig({
    required this.taxEnabled,
    required this.taxLabel,
    required this.taxRateBps,
    required this.isSimulationMode,
  });

  final bool taxEnabled;
  final String taxLabel;
  final int taxRateBps;
  final bool isSimulationMode;

  String get taxDisplayLabel {
    final percent = taxRateBps / 100.0;
    final percentStr = percent == percent.roundToDouble()
        ? '${percent.round()}%'
        : '${percent.toStringAsFixed(1)}%';
    return '$taxLabel $percentStr';
  }
}

/// Hasil perhitungan ringkasan order POS.
class PosCalculationResult {
  const PosCalculationResult({
    required this.subtotal,
    required this.discountAmount,
    required this.netSales,
    required this.taxAmount,
    required this.grandTotal,
    required this.totalHpp,
    required this.grossProfit,
  });

  final int subtotal;
  final int discountAmount;
  final int netSales;
  final int taxAmount;
  final int grandTotal;
  final int totalHpp;
  final int grossProfit;
}
