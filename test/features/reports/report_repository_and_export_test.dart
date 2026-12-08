import 'dart:io';

import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:usahaflow/core/constants/app_constants.dart';
import 'package:usahaflow/core/database/app_database.dart';
import 'package:usahaflow/core/database/database_seeder.dart';
import 'package:usahaflow/core/services/audit_log_service.dart';
import 'package:usahaflow/core/utils/date_formatter.dart';
import 'package:usahaflow/core/utils/fixed_point_math.dart';
import 'package:usahaflow/features/cashier/domain/entities/cart_models.dart';
import 'package:usahaflow/features/finance/data/repositories/finance_repository.dart';
import 'package:usahaflow/features/inventory/data/repositories/inventory_repository.dart';
import 'package:usahaflow/features/inventory/domain/entities/inventory_entities.dart';
import 'package:usahaflow/features/onboarding/domain/entities/business_profile.dart';
import 'package:usahaflow/features/products/data/repositories/product_repository.dart';
import 'package:usahaflow/features/reports/data/repositories/report_repository.dart';
import 'package:usahaflow/features/reports/domain/entities/report_entities.dart';
import 'package:usahaflow/features/reports/domain/services/report_export_service.dart';
import 'package:usahaflow/features/transactions/data/repositories/transaction_repository.dart';
import 'package:usahaflow/features/transactions/domain/entities/transaction_entities.dart';

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    await initializeDateFormatting('id_ID', null);
  });

  group('ReportRepository & ReportExportService', () {
    test('agregasi aktual vs simulasi, 7 hari dashboard, stok, dan ekspor PDF/Excel/CSV', () async {
      final appDb = AppDatabase(
        databaseFactory: databaseFactoryFfi,
        customPath: inMemoryDatabasePath,
      );
      final audit = AuditLogService(appDb);
      final financeRepo = FinanceRepository(
        appDatabase: appDb,
        auditLogService: audit,
      );
      final inventoryRepo = InventoryRepository(
        appDatabase: appDb,
        auditLogService: audit,
      );
      final productRepo = ProductRepository(
        appDatabase: appDb,
        auditLogService: audit,
      );
      final txnRepo = TransactionRepository(
        appDatabase: appDb,
        auditLogService: audit,
      );
      final reportRepo = ReportRepository(
        appDatabase: appDb,
        financeRepository: financeRepo,
      );

      final db = await appDb.database;
      await DatabaseSeeder.seedDemoData(db);
      final products = await productRepo.getProducts();
      final baksoJumbo = products.firstWhere(
        (p) => p.name == 'Bakso Jumbo',
      ); // jual 20.000, HPP 10.000
      final esTeh = products.firstWhere(
        (p) => p.name == 'Es Teh',
      ); // jual 5.000, HPP 2.000

      // Modal awal Rp500.000
      await financeRepo.recordCapitalMovement(
        movementType: 'INITIAL',
        amount: 500000,
        date: DateTime.now(),
        notes: 'Modal awal',
      );

      // Bahan baku + pembelian Rp100.000 (tidak masuk beban operasional)
      final daging = await inventoryRepo.createIngredient(
        name: 'Daging Sapi',
        baseUnit: 'g',
        minStockMilli: FixedPointMath.toMilli(200),
      );
      await inventoryRepo.recordPurchase(
        purchaseDate: DateTime.now(),
        items: <PurchaseItemInput>[
          PurchaseItemInput(
            ingredientId: daging.id,
            inputQuantityMilli: FixedPointMath.toMilli(1),
            inputUnit: 'kg',
            totalCost: 100000,
          ),
        ],
      );

      // Pengeluaran operasional Listrik Rp15.000
      final expCats = await financeRepo.getExpenseCategories();
      final listrikCat = expCats.firstWhere(
        (c) => c.name.toLowerCase().contains('listrik'),
      );
      await financeRepo.recordExpense(
        expenseCategoryId: listrikCat.id,
        amount: 15000,
        date: DateTime.now(),
        notes: 'Token listrik',
      );

      // Transaksi aktual: 2x Bakso Jumbo (40.000) + pajak 10% (4.000) = 44.000
      await txnRepo.checkout(
        CheckoutRequest(
          idempotencyKey: 'rep-real-1',
          items: <CheckoutItemInput>[
            CheckoutItemInput(productId: baksoJumbo.id, quantity: 2),
          ],
          discountType: DiscountType.none,
          discountValue: 0,
          taxEnabled: true,
          taxLabel: 'PPN',
          taxRateBps: 1000,
          paymentMethod: AppConstants.paymentMethodCash,
          amountReceived: 50000,
          isSimulation: false,
        ),
      );

      // Transaksi simulasi QRIS: 1x Es Teh (5.000) -> wajib terisolasi!
      await txnRepo.checkout(
        CheckoutRequest(
          idempotencyKey: 'rep-sim-1',
          items: <CheckoutItemInput>[
            CheckoutItemInput(productId: esTeh.id, quantity: 1),
          ],
          discountType: DiscountType.none,
          discountValue: 0,
          taxEnabled: false,
          taxLabel: 'Pajak',
          taxRateBps: 0,
          paymentMethod: AppConstants.paymentMethodQrisSimulation,
          amountReceived: 5000,
          isSimulation: true,
        ),
      );

      // 1. Uji DashboardAnalytics (khusus aktual)
      final analytics = await reportRepo.getDashboardAnalytics();
      expect(analytics.last7DaysSales.length, 7);
      expect(analytics.last7DaysSales.last.omzet, 40000);
      expect(analytics.last7DaysSales.first.omzet, 0);
      expect(analytics.topProducts.length, 1);
      expect(analytics.topProducts.first.productName, 'Bakso Jumbo');
      expect(analytics.recentTransactions.length, 1);
      expect(analytics.recentTransactions.first.isSimulation, isFalse);

      // 2. Uji ReportBundle Aktual vs Simulasi
      final todayIso = DateFormatter.toIsoDate(DateTime.now());
      final weekStartIso = DateFormatter.toIsoDate(
        DateTime.now().subtract(const Duration(days: 6)),
      );

      final actualBundle = await reportRepo.getReportBundle(
        dateFrom: weekStartIso,
        dateTo: todayIso,
        periodLabel: '7 Hari Terakhir',
        isSimulation: false,
      );
      expect(actualBundle.profitLoss.omzet, 40000);
      expect(actualBundle.profitLoss.totalHpp, 20000);
      expect(actualBundle.profitLoss.grossProfit, 20000);
      expect(actualBundle.profitLoss.operationalExpenses, 15000);
      expect(actualBundle.profitLoss.netProfit, 5000);
      expect(actualBundle.profitLoss.taxCollected, 4000);
      expect(actualBundle.expenseBreakdown.length, 1);
      expect(actualBundle.paymentBreakdown.length, 1);
      expect(actualBundle.stockItems.length, 1);
      expect(actualBundle.totalInventoryValue, 100000);

      final simBundle = await reportRepo.getReportBundle(
        dateFrom: weekStartIso,
        dateTo: todayIso,
        periodLabel: '7 Hari Terakhir',
        isSimulation: true,
      );
      expect(simBundle.profitLoss.omzet, 5000);
      expect(simBundle.profitLoss.totalHpp, 2000);
      expect(simBundle.expenseBreakdown, isEmpty);
      expect(simBundle.topProducts.first.productName, 'Es Teh');

      // 3. Uji Export PDF, Excel, dan CSV ke direktori temp
      const exportService = ReportExportService();
      const profile = BusinessProfile(
        id: 'biz-rep',
        businessName: 'Bakso Mantap Jaya',
        ownerName: 'Sari',
        businessType: 'Bakso',
        createdAt: '2026-12-08T00:00:00.000Z',
        updatedAt: '2026-12-08T00:00:00.000Z',
      );
      final tempDir = await Directory.systemTemp.createTemp(
        'usahaflow_report_test_',
      );
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
        await appDb.close();
      });

      final pdfFile = await exportService.exportToFile(
        format: ReportExportFormat.pdf,
        bundle: actualBundle,
        businessProfile: profile,
        targetDirectory: tempDir,
      );
      final pdfBytes = await pdfFile.readAsBytes();
      expect(pdfBytes.length, greaterThan(500));
      expect(String.fromCharCodes(pdfBytes.take(5)), '%PDF-');

      final xlsxFile = await exportService.exportToFile(
        format: ReportExportFormat.excel,
        bundle: actualBundle,
        businessProfile: profile,
        targetDirectory: tempDir,
      );
      final decodedExcel = Excel.decodeBytes(await xlsxFile.readAsBytes());
      expect(
        decodedExcel.tables.keys,
        containsAll(<String>[
          'Ringkasan',
          'Penjualan_Harian',
          'Produk_Terlaris',
          'Pengeluaran',
          'Stok',
        ]),
      );

      final csvFile = await exportService.exportToFile(
        format: ReportExportFormat.csv,
        bundle: actualBundle,
        businessProfile: profile,
        targetDirectory: tempDir,
      );
      final csvText = await csvFile.readAsString();
      expect(csvText, contains('Bakso Mantap Jaya'));
      expect(csvText, contains('Bakso Jumbo'));
      expect(csvText, contains('LAPORAN USAHAFLOW'));
    });
  });
}
