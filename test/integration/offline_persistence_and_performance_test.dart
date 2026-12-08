import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:usahaflow/core/constants/app_constants.dart';
import 'package:usahaflow/core/constants/unit_constants.dart';
import 'package:usahaflow/core/database/app_database.dart';
import 'package:usahaflow/core/services/audit_log_service.dart';
import 'package:usahaflow/core/utils/date_formatter.dart';
import 'package:usahaflow/core/utils/fixed_point_math.dart';
import 'package:usahaflow/features/authentication/data/datasources/secure_key_value_store.dart';
import 'package:usahaflow/features/authentication/domain/services/pin_service.dart';
import 'package:usahaflow/features/cashier/domain/entities/cart_models.dart';
import 'package:usahaflow/features/finance/data/repositories/finance_repository.dart';
import 'package:usahaflow/features/inventory/data/repositories/inventory_repository.dart';
import 'package:usahaflow/features/inventory/domain/entities/inventory_entities.dart';
import 'package:usahaflow/features/onboarding/data/repositories/onboarding_repository.dart';
import 'package:usahaflow/features/onboarding/domain/entities/business_profile.dart';
import 'package:usahaflow/features/products/data/repositories/product_repository.dart';
import 'package:usahaflow/features/reports/data/repositories/report_repository.dart';
import 'package:usahaflow/features/reports/domain/entities/report_entities.dart';
import 'package:usahaflow/features/reports/domain/services/report_export_service.dart';
import 'package:usahaflow/features/settings/domain/services/backup_restore_service.dart';
import 'package:usahaflow/features/transactions/data/repositories/transaction_repository.dart';
import 'package:usahaflow/features/transactions/domain/entities/transaction_entities.dart';

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    await initializeDateFormatting('id_ID', null);
  });

  group('Phase 8 — Offline Persistence & Performance Verification', () {
    test('seluruh data (profil, PIN, modal, inventori, resep, transaksi aktual/simulasi) bertahan setelah restart DB', () async {
      final tempDir = await Directory.systemTemp.createTemp('uf_persist_');
      final dbPath = p.join(tempDir.path, AppConstants.databaseName);
      final sharedSecureStore = InMemorySecureStore();

      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      // --- Sesi 1: Setup & Transaksi ---
      final db1 = AppDatabase(
        databaseFactory: databaseFactoryFfi,
        customPath: dbPath,
      );
      final audit1 = AuditLogService(db1);
      final pin1 = PinService(
        secureStore: sharedSecureStore,
        appDatabase: db1,
        auditLogService: audit1,
      );
      final onboarding1 = OnboardingRepository(
        appDatabase: db1,
        auditLogService: audit1,
        pinService: pin1,
      );
      final productRepo1 = ProductRepository(
        appDatabase: db1,
        auditLogService: audit1,
      );
      final invRepo1 = InventoryRepository(
        appDatabase: db1,
        auditLogService: audit1,
      );
      final finRepo1 = FinanceRepository(
        appDatabase: db1,
        auditLogService: audit1,
      );
      final txnRepo1 = TransactionRepository(
        appDatabase: db1,
        auditLogService: audit1,
      );
      final backupSvc1 = BackupRestoreService(
        appDatabase: db1,
        auditLogService: audit1,
      );

      await onboarding1.completeOnboarding(
        const OnboardingSubmission(
          businessName: 'Kedai Bakso Lestari',
          ownerName: 'Slamet',
          businessType: 'Bakso & Mie',
          initialCapital: 1000000,
          taxEnabled: true,
          taxLabel: 'PPN',
          taxRateBps: 1000,
          enablePin: true,
          pin: '246810',
          loadDemoData: true,
        ),
      );

      final daging = await invRepo1.createIngredient(
        name: 'Daging Sapi',
        baseUnit: UnitConstants.gram,
        minStockMilli: FixedPointMath.toMilli(200),
      );
      await invRepo1.recordPurchase(
        purchaseDate: DateTime.now(),
        items: <PurchaseItemInput>[
          PurchaseItemInput(
            ingredientId: daging.id,
            inputQuantityMilli: FixedPointMath.toMilli(2),
            inputUnit: UnitConstants.kilogram,
            totalCost: 240000,
          ),
        ],
      );

      final products1 = await productRepo1.getProducts();
      final baksoJumbo = products1.firstWhere((p) => p.name == 'Bakso Jumbo');
      await invRepo1.saveProductRecipe(
        productId: baksoJumbo.id,
        lines: <RecipeLineInput>[
          RecipeLineInput(
            ingredientId: daging.id,
            inputQuantityMilli: FixedPointMath.toMilli(100),
            inputUnit: UnitConstants.gram,
          ),
        ],
        setHppMethodToRecipe: true,
      );

      final expCats = await finRepo1.getExpenseCategories();
      await finRepo1.recordExpense(
        expenseCategoryId: expCats.first.id,
        amount: 25000,
        date: DateTime.now(),
        notes: 'Beli gas',
      );

      await txnRepo1.checkout(
        CheckoutRequest(
          idempotencyKey: 'persist-real-1',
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

      final esTeh = products1.firstWhere((p) => p.name == 'Es Teh');
      await txnRepo1.checkout(
        CheckoutRequest(
          idempotencyKey: 'persist-sim-1',
          items: <CheckoutItemInput>[
            CheckoutItemInput(productId: esTeh.id, quantity: 1),
          ],
          discountType: DiscountType.none,
          discountValue: 0,
          taxEnabled: false,
          taxLabel: 'PPN',
          taxRateBps: 0,
          paymentMethod: AppConstants.paymentMethodQrisSimulation,
          amountReceived: 5000,
          isSimulation: true,
        ),
      );

      await backupSvc1.createBackupZip(targetDirectory: tempDir);
      await db1.close();

      // --- Sesi 2: Simulasi Cold Restart Aplikasi ---
      final db2 = AppDatabase(
        databaseFactory: databaseFactoryFfi,
        customPath: dbPath,
      );
      try {
        final audit2 = AuditLogService(db2);
        final pin2 = PinService(
          secureStore: sharedSecureStore,
          appDatabase: db2,
          auditLogService: audit2,
        );
        final onboarding2 = OnboardingRepository(
          appDatabase: db2,
          auditLogService: audit2,
          pinService: pin2,
        );
        final finRepo2 = FinanceRepository(
          appDatabase: db2,
          auditLogService: audit2,
        );
        final repRepo2 = ReportRepository(
          appDatabase: db2,
          financeRepository: finRepo2,
        );

        expect(await db2.checkIntegrity(), isTrue);
        expect(await onboarding2.isOnboardingCompleted(), isTrue);
        expect(await pin2.isPinEnabled(), isTrue);
        expect((await pin2.verifyPin('246810')).isSuccess, isTrue);

        final profile2 = await onboarding2.getBusinessProfile();
        expect(profile2?.businessName, 'Kedai Bakso Lestari');

        final todayIso = DateFormatter.toIsoDate(DateTime.now());
        final actualBundle = await repRepo2.getReportBundle(
          dateFrom: todayIso,
          dateTo: todayIso,
          periodLabel: 'Hari Ini',
          isSimulation: false,
        );
        // 2x Bakso Jumbo (jual 20.000, HPP resep 12.000) -> Omzet 40.000, HPP 24.000, Laba Kotor 16.000
        // Pengeluaran gas 25.000 -> Laba Bersih -9.000, Pajak terpisah 4.000
        expect(actualBundle.profitLoss.omzet, 40000);
        expect(actualBundle.profitLoss.totalHpp, 24000);
        expect(actualBundle.profitLoss.grossProfit, 16000);
        expect(actualBundle.profitLoss.netProfit, -9000);
        expect(actualBundle.profitLoss.taxCollected, 4000);

        final simBundle = await repRepo2.getReportBundle(
          dateFrom: todayIso,
          dateTo: todayIso,
          periodLabel: 'Hari Ini',
          isSimulation: true,
        );
        expect(simBundle.profitLoss.omzet, 5000);
      } finally {
        await db2.close();
      }
    });

    test('performa pagination, laporan analitik, dan ekspor untuk 150 transaksi berlangsung cepat dan konsisten', () async {
      final appDb = AppDatabase(
        databaseFactory: databaseFactoryFfi,
        customPath: inMemoryDatabasePath,
      );
      final audit = AuditLogService(appDb);
      final pin = PinService(
        secureStore: InMemorySecureStore(),
        appDatabase: appDb,
        auditLogService: audit,
      );
      final onboarding = OnboardingRepository(
        appDatabase: appDb,
        auditLogService: audit,
        pinService: pin,
      );
      final productRepo = ProductRepository(
        appDatabase: appDb,
        auditLogService: audit,
      );
      final txnRepo = TransactionRepository(
        appDatabase: appDb,
        auditLogService: audit,
      );
      final finRepo = FinanceRepository(
        appDatabase: appDb,
        auditLogService: audit,
      );
      final repRepo = ReportRepository(
        appDatabase: appDb,
        financeRepository: finRepo,
      );
      final tempDir = await Directory.systemTemp.createTemp('uf_perf_');

      addTearDown(() async {
        await appDb.close();
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      await onboarding.completeOnboarding(
        const OnboardingSubmission(
          businessName: 'Warung Cepat Saji',
          ownerName: 'Dian',
          businessType: 'Warung Makan',
          loadDemoData: true,
        ),
      );
      final products = await productRepo.getProducts();
      final bakso = products.firstWhere((p) => p.name == 'Bakso Biasa');

      final sw = Stopwatch()..start();
      for (var i = 0; i < 150; i++) {
        await txnRepo.checkout(
          CheckoutRequest(
            idempotencyKey: 'perf-txn-$i',
            items: <CheckoutItemInput>[
              CheckoutItemInput(productId: bakso.id, quantity: 1),
            ],
            discountType: DiscountType.none,
            discountValue: 0,
            taxEnabled: true,
            taxLabel: 'Pajak',
            taxRateBps: 1000,
            paymentMethod: AppConstants.paymentMethodCash,
            amountReceived: 20000,
            isSimulation: false,
          ),
        );
      }

      // Uji pagination halaman 1 & 2 tanpa duplikasi
      final page1 = await txnRepo.getTransactions(limit: 20, offset: 0);
      final page2 = await txnRepo.getTransactions(limit: 20, offset: 20);
      expect(page1.length, 20);
      expect(page2.length, 20);
      final ids1 = page1.map((t) => t.id).toSet();
      final ids2 = page2.map((t) => t.id).toSet();
      expect(ids1.intersection(ids2), isEmpty);

      // Uji laporan & ekspor
      final todayIso = DateFormatter.toIsoDate(DateTime.now());
      final bundle = await repRepo.getReportBundle(
        dateFrom: todayIso,
        dateTo: todayIso,
        periodLabel: 'Hari Ini',
        isSimulation: false,
      );
      expect(bundle.profitLoss.transactionCount, 150);
      expect(bundle.profitLoss.omzet, 150 * 15000);

      const exportSvc = ReportExportService();
      final profile = await onboarding.getBusinessProfile();
      final pdfFile = await exportSvc.exportToFile(
        format: ReportExportFormat.pdf,
        bundle: bundle,
        businessProfile: profile,
        targetDirectory: tempDir,
      );
      final xlsxFile = await exportSvc.exportToFile(
        format: ReportExportFormat.excel,
        bundle: bundle,
        businessProfile: profile,
        targetDirectory: tempDir,
      );
      final csvFile = await exportSvc.exportToFile(
        format: ReportExportFormat.csv,
        bundle: bundle,
        businessProfile: profile,
        targetDirectory: tempDir,
      );
      sw.stop();

      expect(await pdfFile.exists(), isTrue);
      expect(await xlsxFile.exists(), isTrue);
      expect(await csvFile.exists(), isTrue);
      expect(sw.elapsedMilliseconds, lessThan(15000));
    });
  });
}
