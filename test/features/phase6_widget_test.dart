import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:usahaflow/app.dart';
import 'package:usahaflow/core/constants/app_constants.dart';
import 'package:usahaflow/core/constants/app_strings.dart';
import 'package:usahaflow/core/database/app_database.dart';
import 'package:usahaflow/core/database/database_schema.dart';
import 'package:usahaflow/core/database/database_seeder.dart';
import 'package:usahaflow/core/services/audit_log_service.dart';
import 'package:usahaflow/features/authentication/data/datasources/secure_key_value_store.dart';
import 'package:usahaflow/features/authentication/presentation/providers/auth_providers.dart';
import 'package:usahaflow/features/cashier/domain/entities/cart_models.dart';
import 'package:usahaflow/features/finance/data/repositories/finance_repository.dart';
import 'package:usahaflow/features/products/data/repositories/product_repository.dart';
import 'package:usahaflow/features/transactions/data/repositories/transaction_repository.dart';
import 'package:usahaflow/features/transactions/domain/entities/transaction_entities.dart';
import 'package:usahaflow/shared/providers/database_provider.dart';

Future<void> _pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 10),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 50));
    if (finder.evaluate().isNotEmpty) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
  }
}

Future<void> _settleAndCloseDb(WidgetTester tester, AppDatabase testDb) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 25));
  }
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.runAsync(() => testDb.close());
  await tester.pump();
}

Future<AppDatabase> _seedReportFixture(WidgetTester tester) async {
  final testDb = AppDatabase(
    databaseFactory: databaseFactoryFfi,
    customPath: inMemoryDatabasePath,
  );
  await tester.runAsync(() async {
    await testDb.setSetting(
      SettingKeys.onboardingCompleted,
      'true',
      updatedAtIso: '2026-12-08T02:00:00.000Z',
    );
    final db = await testDb.database;
    await db.insert(DatabaseTables.businessProfiles, <String, Object?>{
      'id': 'biz-rep-widget',
      'business_name': 'Warung Bakso Berkah',
      'owner_name': 'Hendra',
      'business_type': 'Bakso & Mie',
      'created_at': '2026-12-08T02:00:00.000Z',
      'updated_at': '2026-12-08T02:00:00.000Z',
    });
    await DatabaseSeeder.seedDemoData(db);

    final audit = AuditLogService(testDb);
    final financeRepo = FinanceRepository(
      appDatabase: testDb,
      auditLogService: audit,
    );
    final productRepo = ProductRepository(
      appDatabase: testDb,
      auditLogService: audit,
    );
    final txnRepo = TransactionRepository(
      appDatabase: testDb,
      auditLogService: audit,
    );
    final products = await productRepo.getProducts();
    final bakso = products.firstWhere((p) => p.name == 'Bakso Jumbo');
    final esTeh = products.firstWhere((p) => p.name == 'Es Teh');

    await financeRepo.recordCapitalMovement(
      movementType: 'INITIAL',
      amount: 1000000,
      date: DateTime.now(),
      notes: 'Modal awal',
    );
    await txnRepo.checkout(
      CheckoutRequest(
        idempotencyKey: 'p6-real-1',
        items: <CheckoutItemInput>[
          CheckoutItemInput(productId: bakso.id, quantity: 2),
        ],
        discountType: DiscountType.none,
        discountValue: 0,
        taxEnabled: false,
        taxLabel: 'Pajak',
        taxRateBps: 0,
        paymentMethod: AppConstants.paymentMethodCash,
        amountReceived: 50000,
        isSimulation: false,
      ),
    );
    await txnRepo.checkout(
      CheckoutRequest(
        idempotencyKey: 'p6-sim-1',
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
  });
  return testDb;
}

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    await initializeDateFormatting('id_ID', null);
  });

  testWidgets(
    'Dashboard menampilkan KPI aktual, grafik 7 hari, produk terlaris, dan transaksi terakhir',
    (tester) async {
      final testDb = await _seedReportFixture(tester);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(testDb),
            secureStoreProvider.overrideWithValue(InMemorySecureStore()),
          ],
          child: const UsahaFlowApp(),
        ),
      );
      await _pumpUntilFound(tester, find.text('Halo, Hendra'));
      // Scroll ke bagian analitik lalu tunggu query FFI selesai dimuat.
      await tester.drag(find.byType(ListView).first, const Offset(0, -450));
      await _pumpUntilFound(tester, find.text('Penjualan 7 Hari Terakhir'));
      await _pumpUntilFound(tester, find.text('Bakso Jumbo'));
      expect(find.text('Penjualan 7 Hari Terakhir'), findsOneWidget);
      expect(find.text('Produk Terlaris'), findsOneWidget);
      expect(find.text('Bakso Jumbo'), findsOneWidget);

      await tester.drag(find.byType(ListView).first, const Offset(0, -450));
      await _pumpUntilFound(tester, find.text('Transaksi Terakhir'));
      expect(find.text('Transaksi Terakhir'), findsOneWidget);
      // Es Teh hanya ada pada transaksi simulasi sehingga tidak muncul di produk terlaris aktual.
      expect(find.text('Es Teh'), findsNothing);

      await _settleAndCloseDb(tester, testDb);
    },
  );

  testWidgets(
    'Halaman Laporan mendukung mode Aktual/Simulasi, filter periode, tab Laba Rugi/Stok, dan sheet Ekspor',
    (tester) async {
      final testDb = await _seedReportFixture(tester);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(testDb),
            secureStoreProvider.overrideWithValue(InMemorySecureStore()),
          ],
          child: const UsahaFlowApp(),
        ),
      );
      await _pumpUntilFound(tester, find.text(AppStrings.navReports));

      await tester.tap(find.text(AppStrings.navReports));
      await _pumpUntilFound(tester, find.text('Omzet Periode'));
      await tester.pumpAndSettle();

      // Mode Aktual menampilkan omzet Bakso Jumbo (Rp40.000)
      expect(find.text('Rp40.000'), findsWidgets);

      // Pindah ke tab Laba Rugi
      await tester.tap(find.text('Laba Rugi'));
      await tester.pumpAndSettle();
      expect(find.text('Laporan Laba Rugi'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Pajak Pungutan (bukan omzet/laba)'),
        200,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .last,
      );
      expect(find.text('Pajak Pungutan (bukan omzet/laba)'), findsOneWidget);

      // Pindah ke tab Stok
      await tester.tap(find.text('Stok'));
      await tester.pumpAndSettle();
      expect(find.text('Nilai Persediaan'), findsOneWidget);

      // Beralih ke mode Laporan Simulasi -> hanya Es Teh Rp5.000
      await tester.tap(find.text('Laporan Simulasi'));
      await _pumpUntilFound(
        tester,
        find.text(
          'Mode Simulasi aktif: hanya menampilkan transaksi DEMO & QRIS Simulasi, terpisah dari laporan aktual.',
        ),
      );
      await tester.tap(find.text('Ringkasan'));
      await _pumpUntilFound(tester, find.text('Rp5.000'));
      expect(find.text('Rp5.000'), findsWidgets);

      // Buka bottom sheet Ekspor
      await tester.tap(find.byTooltip('Ekspor Laporan'));
      await tester.pumpAndSettle();
      expect(find.text('Ekspor PDF (.pdf)'), findsOneWidget);
      expect(find.text('Ekspor Excel (.xlsx)'), findsOneWidget);
      expect(find.text('Ekspor CSV (.csv)'), findsOneWidget);

      await _settleAndCloseDb(tester, testDb);
    },
  );
}
