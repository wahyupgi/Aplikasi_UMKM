import 'package:sqflite/sqflite.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_schema.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../finance/data/repositories/finance_repository.dart';
import '../../../finance/domain/entities/finance_entities.dart';
import '../../../transactions/domain/entities/transaction_entities.dart';
import '../../domain/entities/report_entities.dart';

/// Repository query agregasi laporan keuangan, penjualan, stok, dan analitik dashboard.
class ReportRepository {
  ReportRepository({
    required this._appDatabase,
    required this._financeRepository,
  });

  final AppDatabase _appDatabase;
  final FinanceRepository _financeRepository;

  /// Mengambil data analitik aktual Dashboard: penjualan 7 hari terakhir,
  /// top 5 produk terlaris, dan 5 transaksi aktual terakhir.
  Future<DashboardAnalytics> getDashboardAnalytics({
    DateTime? referenceDate,
  }) async {
    final now = referenceDate ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final sevenDaysAgo = today.subtract(const Duration(days: 6));
    final dateFrom = DateFormatter.toIsoDate(sevenDaysAgo);
    final dateTo = DateFormatter.toIsoDate(today);

    final db = await _appDatabase.database;
    final series = await _buildDailySeries(
      db: db,
      dateFrom: dateFrom,
      dateTo: dateTo,
      isSimulation: false,
    );
    final topProducts = await _queryTopProducts(
      db: db,
      isSimulation: false,
      limit: 5,
    );

    final recentRows = await db.query(
      DatabaseTables.transactions,
      where: 'is_simulation = 0',
      orderBy: 'created_at DESC',
      limit: 5,
    );

    return DashboardAnalytics(
      last7DaysSales: series,
      topProducts: topProducts,
      recentTransactions: recentRows.map(TransactionEntity.fromMap).toList(),
    );
  }

  /// Mengambil seluruh data laporan terintegrasi sesuai rentang tanggal & mode.
  Future<ReportBundle> getReportBundle({
    required String dateFrom,
    required String dateTo,
    required String periodLabel,
    bool isSimulation = false,
  }) async {
    final db = await _appDatabase.database;

    final profitLoss = await _financeRepository.getProfitLossSummary(
      dateFrom: dateFrom,
      dateTo: dateTo,
      isSimulation: isSimulation,
    );
    final cashFlowSummary = await _financeRepository.getCashFlowSummary(
      dateFrom: dateFrom,
      dateTo: dateTo,
      isSimulation: isSimulation,
    );
    final capitalSummary = isSimulation
        ? const CapitalSummary(
            initialCapital: 0,
            totalDeposits: 0,
            totalWithdrawals: 0,
            netCapital: 0,
          )
        : await _financeRepository.getCapitalSummary();

    final dailySeries = await _buildDailySeries(
      db: db,
      dateFrom: dateFrom,
      dateTo: dateTo,
      isSimulation: isSimulation,
    );
    final topProducts = await _queryTopProducts(
      db: db,
      dateFrom: dateFrom,
      dateTo: dateTo,
      isSimulation: isSimulation,
      limit: 20,
    );
    final paymentBreakdown = await _queryPaymentBreakdown(
      db: db,
      dateFrom: dateFrom,
      dateTo: dateTo,
      isSimulation: isSimulation,
    );
    final expenseBreakdown = isSimulation
        ? const <ExpenseCategoryBreakdown>[]
        : await _queryExpenseBreakdown(
            db: db,
            dateFrom: dateFrom,
            dateTo: dateTo,
          );
    final stockItems = await _queryStockItems(db);
    final totalInventoryValue = stockItems.fold<int>(
      0,
      (sum, item) => sum + item.inventoryValueRp,
    );
    final lowStockCount = stockItems.where((item) => item.isLowStock).length;

    final txnRows = await db.query(
      DatabaseTables.transactions,
      where: 'is_simulation = ? AND business_date >= ? AND business_date <= ?',
      whereArgs: <Object?>[isSimulation ? 1 : 0, dateFrom, dateTo],
      orderBy: 'created_at DESC',
      limit: 100,
    );

    return ReportBundle(
      dateFrom: dateFrom,
      dateTo: dateTo,
      periodLabel: periodLabel,
      isSimulation: isSimulation,
      profitLoss: profitLoss,
      capitalSummary: capitalSummary,
      cashFlowSummary: cashFlowSummary,
      dailySeries: dailySeries,
      topProducts: topProducts,
      paymentBreakdown: paymentBreakdown,
      expenseBreakdown: expenseBreakdown,
      stockItems: stockItems,
      totalInventoryValue: totalInventoryValue,
      lowStockCount: lowStockCount,
      transactions: txnRows.map(TransactionEntity.fromMap).toList(),
    );
  }

  Future<List<DailySalesPoint>> _buildDailySeries({
    required Database db,
    required String dateFrom,
    required String dateTo,
    required bool isSimulation,
  }) async {
    final txnRows = await db.rawQuery(
      '''
      SELECT
        business_date AS dt,
        COALESCE(SUM(CASE WHEN payment_status IN ('${AppConstants.statusPaid}', '${AppConstants.statusReturned}') THEN subtotal ELSE 0 END), 0) AS omzet,
        COALESCE(SUM(CASE WHEN payment_status = '${AppConstants.statusPaid}' THEN net_sales ELSE 0 END), 0) AS net_sales,
        COALESCE(SUM(CASE WHEN payment_status = '${AppConstants.statusPaid}' THEN total_hpp ELSE 0 END), 0) AS total_hpp,
        COALESCE(SUM(CASE WHEN payment_status = '${AppConstants.statusPaid}' THEN 1 ELSE 0 END), 0) AS txn_count
      FROM ${DatabaseTables.transactions}
      WHERE is_simulation = ? AND business_date >= ? AND business_date <= ?
      GROUP BY business_date
      ORDER BY business_date ASC
      ''',
      <Object?>[isSimulation ? 1 : 0, dateFrom, dateTo],
    );

    final expByDate = <String, int>{};
    final otherIncByDate = <String, int>{};
    if (!isSimulation) {
      final expRows = await db.rawQuery(
        '''
        SELECT expense_date AS dt, COALESCE(SUM(amount), 0) AS total_amt
        FROM ${DatabaseTables.expenses}
        WHERE expense_date >= ? AND expense_date <= ?
        GROUP BY expense_date
        ''',
        <Object?>[dateFrom, dateTo],
      );
      for (final r in expRows) {
        expByDate[r['dt'] as String] = (r['total_amt'] as int?) ?? 0;
      }

      final incRows = await db.rawQuery(
        '''
        SELECT income_date AS dt, COALESCE(SUM(amount), 0) AS total_amt
        FROM ${DatabaseTables.otherIncomes}
        WHERE income_date >= ? AND income_date <= ?
        GROUP BY income_date
        ''',
        <Object?>[dateFrom, dateTo],
      );
      for (final r in incRows) {
        otherIncByDate[r['dt'] as String] = (r['total_amt'] as int?) ?? 0;
      }
    }

    final txnByDate = <String, Map<String, Object?>>{
      for (final row in txnRows) row['dt'] as String: row,
    };

    final start = DateTime.tryParse(dateFrom);
    final end = DateTime.tryParse(dateTo);
    final dates = <String>[];
    if (start != null && end != null && !end.isBefore(start)) {
      final totalDays = end.difference(start).inDays + 1;
      if (totalDays <= 31) {
        for (var i = 0; i < totalDays; i++) {
          dates.add(DateFormatter.toIsoDate(start.add(Duration(days: i))));
        }
      } else {
        final merged = <String>{
          ...txnByDate.keys,
          ...expByDate.keys,
          ...otherIncByDate.keys,
        }.toList()..sort();
        dates.addAll(merged);
      }
    } else {
      final merged = <String>{
        ...txnByDate.keys,
        ...expByDate.keys,
        ...otherIncByDate.keys,
      }.toList()..sort();
      dates.addAll(merged);
    }

    return dates.map((dt) {
      final row = txnByDate[dt];
      final omzet = (row?['omzet'] as int?) ?? 0;
      final netSales = (row?['net_sales'] as int?) ?? 0;
      final totalHpp = (row?['total_hpp'] as int?) ?? 0;
      final txnCount = (row?['txn_count'] as int?) ?? 0;
      final expenses = expByDate[dt] ?? 0;
      final otherInc = otherIncByDate[dt] ?? 0;
      final grossProfit = netSales - totalHpp;
      final netProfit = grossProfit + otherInc - expenses;
      return DailySalesPoint(
        dateIso: dt,
        omzet: omzet,
        netSales: netSales,
        totalHpp: totalHpp,
        grossProfit: grossProfit,
        expenses: expenses,
        netProfit: netProfit,
        transactionCount: txnCount,
      );
    }).toList();
  }

  Future<List<TopProductItem>> _queryTopProducts({
    required Database db,
    String? dateFrom,
    String? dateTo,
    required bool isSimulation,
    int limit = 10,
  }) async {
    final conditions = <String>[
      't.is_simulation = ?',
      "t.payment_status = '${AppConstants.statusPaid}'",
    ];
    final args = <Object?>[isSimulation ? 1 : 0];
    if (dateFrom != null && dateFrom.isNotEmpty) {
      conditions.add('t.business_date >= ?');
      args.add(dateFrom);
    }
    if (dateTo != null && dateTo.isNotEmpty) {
      conditions.add('t.business_date <= ?');
      args.add(dateTo);
    }
    args.add(limit);

    final rows = await db.rawQuery('''
      SELECT
        COALESCE(ti.product_id, ti.product_name_snapshot) AS prod_id,
        ti.product_name_snapshot AS prod_name,
        ti.unit_snapshot AS unit_name,
        COALESCE(SUM(ti.quantity), 0) AS qty_sold,
        COALESCE(SUM(ti.line_subtotal), 0) AS total_rev,
        COALESCE(SUM(ti.line_hpp), 0) AS total_hpp
      FROM ${DatabaseTables.transactionItems} ti
      INNER JOIN ${DatabaseTables.transactions} t ON t.id = ti.transaction_id
      WHERE ${conditions.join(' AND ')}
      GROUP BY prod_id, ti.product_name_snapshot, ti.unit_snapshot
      ORDER BY qty_sold DESC, total_rev DESC
      LIMIT ?
    ''', args);

    return rows.map((row) {
      final rev = (row['total_rev'] as int?) ?? 0;
      final hpp = (row['total_hpp'] as int?) ?? 0;
      return TopProductItem(
        productId: row['prod_id'] as String,
        productName: row['prod_name'] as String,
        unit: row['unit_name'] as String,
        quantitySold: (row['qty_sold'] as int?) ?? 0,
        totalRevenue: rev,
        totalHpp: hpp,
        grossProfit: rev - hpp,
      );
    }).toList();
  }

  Future<List<PaymentMethodBreakdown>> _queryPaymentBreakdown({
    required Database db,
    required String dateFrom,
    required String dateTo,
    required bool isSimulation,
  }) async {
    final rows = await db.rawQuery(
      '''
      SELECT
        payment_method,
        COUNT(*) AS txn_count,
        COALESCE(SUM(grand_total), 0) AS total_amount
      FROM ${DatabaseTables.transactions}
      WHERE is_simulation = ?
        AND payment_status = '${AppConstants.statusPaid}'
        AND business_date >= ?
        AND business_date <= ?
      GROUP BY payment_method
      ORDER BY total_amount DESC
      ''',
      <Object?>[isSimulation ? 1 : 0, dateFrom, dateTo],
    );

    return rows
        .map(
          (r) => PaymentMethodBreakdown(
            paymentMethod: r['payment_method'] as String,
            transactionCount: (r['txn_count'] as int?) ?? 0,
            totalAmount: (r['total_amount'] as int?) ?? 0,
          ),
        )
        .toList();
  }

  Future<List<ExpenseCategoryBreakdown>> _queryExpenseBreakdown({
    required Database db,
    required String dateFrom,
    required String dateTo,
  }) async {
    final rows = await db.rawQuery(
      '''
      SELECT
        ec.id AS category_id,
        ec.name AS category_name,
        COALESCE(SUM(e.amount), 0) AS total_amount,
        COUNT(*) AS entry_count
      FROM ${DatabaseTables.expenses} e
      INNER JOIN ${DatabaseTables.expenseCategories} ec
        ON ec.id = e.expense_category_id
      WHERE e.expense_date >= ? AND e.expense_date <= ?
      GROUP BY ec.id, ec.name
      ORDER BY total_amount DESC
      ''',
      <Object?>[dateFrom, dateTo],
    );

    return rows
        .map(
          (r) => ExpenseCategoryBreakdown(
            categoryId: r['category_id'] as String,
            categoryName: r['category_name'] as String,
            totalAmount: (r['total_amount'] as int?) ?? 0,
            entryCount: (r['entry_count'] as int?) ?? 0,
          ),
        )
        .toList();
  }

  Future<List<StockReportItem>> _queryStockItems(Database db) async {
    final items = <StockReportItem>[];

    final ingRows = await db.query(
      DatabaseTables.ingredients,
      where: 'is_active = 1',
      orderBy: 'LOWER(name) ASC',
    );
    for (final row in ingRows) {
      final qtyMilli = (row['stock_qty_milli'] as int?) ?? 0;
      final minMilli = (row['min_stock_milli'] as int?) ?? 0;
      final avgCostMilli = (row['avg_unit_cost_milli'] as int?) ?? 0;
      final valueRp = ((qtyMilli * avgCostMilli) / 1000000).round();
      final isLow = qtyMilli <= 0 || (minMilli > 0 && qtyMilli <= minMilli);
      items.add(
        StockReportItem(
          itemType: 'INGREDIENT',
          id: row['id'] as String,
          name: row['name'] as String,
          unit: row['base_unit'] as String,
          stockQtyMilli: qtyMilli,
          minStockMilli: minMilli,
          unitCostMilli: avgCostMilli,
          inventoryValueRp: valueRp,
          isLowStock: isLow,
        ),
      );
    }

    final prodRows = await db.query(
      DatabaseTables.products,
      where: "is_active = 1 AND stock_mode = '${AppConstants.stockModeDirect}'",
      orderBy: 'LOWER(name) ASC',
    );
    for (final row in prodRows) {
      final qtyMilli = (row['stock_qty_milli'] as int?) ?? 0;
      final minMilli = (row['min_stock_milli'] as int?) ?? 0;
      final hppAmount = (row['hpp_amount'] as int?) ?? 0;
      final valueRp = ((qtyMilli * hppAmount) / 1000).round();
      final isLow = qtyMilli <= 0 || (minMilli > 0 && qtyMilli <= minMilli);
      items.add(
        StockReportItem(
          itemType: 'PRODUCT',
          id: row['id'] as String,
          name: row['name'] as String,
          unit: row['unit'] as String,
          stockQtyMilli: qtyMilli,
          minStockMilli: minMilli,
          unitCostMilli: hppAmount * 1000,
          inventoryValueRp: valueRp,
          isLowStock: isLow,
        ),
      );
    }

    return items;
  }
}
