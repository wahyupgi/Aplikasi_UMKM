import '../../../../core/utils/fixed_point_math.dart';
import '../../../finance/domain/entities/finance_entities.dart';
import '../../../transactions/domain/entities/transaction_entities.dart';

/// Jenis filter periode laporan.
enum ReportPeriodType { today, weekly, monthly, yearly, custom }

/// Format file ekspor laporan.
enum ReportExportFormat { pdf, excel, csv }

/// Titik data penjualan & laba per tanggal untuk grafik tren.
class DailySalesPoint {
  const DailySalesPoint({
    required this.dateIso,
    required this.omzet,
    required this.netSales,
    required this.totalHpp,
    required this.grossProfit,
    required this.expenses,
    required this.netProfit,
    required this.transactionCount,
  });

  final String dateIso;
  final int omzet;
  final int netSales;
  final int totalHpp;
  final int grossProfit;
  final int expenses;
  final int netProfit;
  final int transactionCount;
}

/// Rangkuman produk terlaris pada periode laporan atau dashboard.
class TopProductItem {
  const TopProductItem({
    required this.productId,
    required this.productName,
    required this.unit,
    required this.quantitySold,
    required this.totalRevenue,
    required this.totalHpp,
    required this.grossProfit,
  });

  final String productId;
  final String productName;
  final String unit;
  final int quantitySold;
  final int totalRevenue;
  final int totalHpp;
  final int grossProfit;
}

/// Breakdown transaksi per metode pembayaran (`CASH`, `QRIS_SIMULATION`).
class PaymentMethodBreakdown {
  const PaymentMethodBreakdown({
    required this.paymentMethod,
    required this.transactionCount,
    required this.totalAmount,
  });

  final String paymentMethod;
  final int transactionCount;
  final int totalAmount;
}

/// Breakdown pengeluaran per kategori pengeluaran.
class ExpenseCategoryBreakdown {
  const ExpenseCategoryBreakdown({
    required this.categoryId,
    required this.categoryName,
    required this.totalAmount,
    required this.entryCount,
  });

  final String categoryId;
  final String categoryName;
  final int totalAmount;
  final int entryCount;
}

/// Item ringkasan stok bahan baku dan produk bertipe stok langsung.
class StockReportItem {
  const StockReportItem({
    required this.itemType,
    required this.id,
    required this.name,
    required this.unit,
    required this.stockQtyMilli,
    required this.minStockMilli,
    required this.unitCostMilli,
    required this.inventoryValueRp,
    required this.isLowStock,
  });

  final String itemType; // 'INGREDIENT' | 'PRODUCT'
  final String id;
  final String name;
  final String unit;
  final int stockQtyMilli;
  final int minStockMilli;
  final int unitCostMilli;
  final int inventoryValueRp;
  final bool isLowStock;

  bool get isOutOfStock => stockQtyMilli <= 0;

  String get formattedStock {
    final qty = FixedPointMath.fromMilli(stockQtyMilli);
    final str = qty == qty.roundToDouble()
        ? qty.round().toString()
        : qty
              .toStringAsFixed(2)
              .replaceFirst(RegExp(r'0+$'), '')
              .replaceFirst(RegExp(r'\.$'), '');
    return '$str $unit';
  }
}

/// Bundel data lengkap laporan analitik & keuangan untuk satu periode.
class ReportBundle {
  const ReportBundle({
    required this.dateFrom,
    required this.dateTo,
    required this.periodLabel,
    required this.isSimulation,
    required this.profitLoss,
    required this.capitalSummary,
    required this.cashFlowSummary,
    required this.dailySeries,
    required this.topProducts,
    required this.paymentBreakdown,
    required this.expenseBreakdown,
    required this.stockItems,
    required this.totalInventoryValue,
    required this.lowStockCount,
    required this.transactions,
  });

  final String dateFrom;
  final String dateTo;
  final String periodLabel;
  final bool isSimulation;
  final ProfitLossSummary profitLoss;
  final CapitalSummary capitalSummary;
  final CashFlowSummary cashFlowSummary;
  final List<DailySalesPoint> dailySeries;
  final List<TopProductItem> topProducts;
  final List<PaymentMethodBreakdown> paymentBreakdown;
  final List<ExpenseCategoryBreakdown> expenseBreakdown;
  final List<StockReportItem> stockItems;
  final int totalInventoryValue;
  final int lowStockCount;
  final List<TransactionEntity> transactions;
}

/// Data analitik aktual untuk halaman Dashboard (grafik 7 hari, terlaris, transaksi terakhir).
class DashboardAnalytics {
  const DashboardAnalytics({
    required this.last7DaysSales,
    required this.topProducts,
    required this.recentTransactions,
  });

  final List<DailySalesPoint> last7DaysSales;
  final List<TopProductItem> topProducts;
  final List<TransactionEntity> recentTransactions;
}
