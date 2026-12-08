import '../constants/app_constants.dart';
import '../constants/unit_constants.dart';

/// Utilitas aritmetika integer & fixed-point (milli-unit = 1/1000) agar akurat
/// untuk kuantitas pecahan, konversi satuan, Weighted Average Cost, dan pajak.
abstract final class FixedPointMath {
  static const int scale = AppConstants.fixedPointScale; // 1000
  static const int _scaleSquared = scale * scale; // 1.000.000

  /// Mengonversi nilai desimal ke milli-unit (`1.5 -> 1500`).
  static int toMilli(double value) => (value * scale).round();

  /// Mengonversi milli-unit ke nilai desimal (`1500 -> 1.5`).
  static double fromMilli(int milli) => milli / scale;

  /// Mengonversi kuantitas input (dalam milli-unit) ke satuan dasar (milli-unit).
  /// Contoh: `1.5 kg` (`1500` milli) -> `1500000` milli gram (`1500 g`).
  static int convertToBaseMilli({
    required int inputQuantityMilli,
    required String inputUnit,
  }) {
    if (inputQuantityMilli < 0) {
      throw ArgumentError.value(
        inputQuantityMilli,
        'inputQuantityMilli',
        'Kuantitas tidak boleh negatif',
      );
    }
    final multiplier = UnitConstants.multiplierToBase(inputUnit);
    return inputQuantityMilli * multiplier;
  }

  /// Menghitung biaya baris resep dalam Rupiah bulat dari kuantitas satuan dasar
  /// (milli) dan biaya rata-rata per satuan dasar (milli Rupiah).
  static int calculateLineCostRp({
    required int quantityBaseMilli,
    required int unitCostMilli,
  }) {
    if (quantityBaseMilli <= 0 || unitCostMilli <= 0) return 0;
    return ((quantityBaseMilli * unitCostMilli) / _scaleSquared).round();
  }

  /// Menghitung biaya satuan (dalam milli Rupiah per satuan dasar) dari total
  /// biaya pembelian dan kuantitas dalam satuan dasar (milli).
  static int calculateUnitCostMilli({
    required int totalCostRp,
    required int baseQuantityMilli,
  }) {
    if (baseQuantityMilli <= 0) {
      throw ArgumentError.value(
        baseQuantityMilli,
        'baseQuantityMilli',
        'Kuantitas dasar harus lebih dari nol',
      );
    }
    if (totalCostRp <= 0) return 0;
    return ((totalCostRp * _scaleSquared) / baseQuantityMilli).round();
  }

  /// Menghitung Weighted Average Cost (milli Rupiah per satuan dasar) baru
  /// setelah pembelian bahan baku masuk.
  static int calculateWeightedAverageCostMilli({
    required int currentStockMilli,
    required int currentAvgCostMilli,
    required int addedBaseQuantityMilli,
    required int totalPurchaseCostRp,
  }) {
    if (addedBaseQuantityMilli <= 0) {
      throw ArgumentError.value(
        addedBaseQuantityMilli,
        'addedBaseQuantityMilli',
        'Kuantitas pembelian harus lebih dari nol',
      );
    }
    final safeCurrentStock = currentStockMilli < 0 ? 0 : currentStockMilli;
    final newTotalStockMilli = safeCurrentStock + addedBaseQuantityMilli;
    if (newTotalStockMilli <= 0) return 0;

    final existingInventoryValueMilli =
        safeCurrentStock * currentAvgCostMilli; // skala 10^6
    final incomingValueMilli =
        totalPurchaseCostRp * _scaleSquared; // skala 10^6
    final totalValueMilli = existingInventoryValueMilli + incomingValueMilli;

    return (totalValueMilli / newTotalStockMilli).round();
  }

  /// Menghitung nominal berdasarkan tarif basis points (1000 bps = 10%).
  static int calculatePercentageBps({
    required int baseAmount,
    required int rateBps,
  }) {
    if (baseAmount <= 0 || rateBps <= 0) return 0;
    return ((baseAmount * rateBps) / AppConstants.basisPointsScale).round();
  }

  /// Menghitung margin persentase (0.0 jika penjualan bersih <= 0, anti division by zero).
  static double calculateMarginPercent({
    required int profit,
    required int netSales,
  }) {
    if (netSales <= 0) return 0.0;
    return (profit / netSales) * 100.0;
  }
}
