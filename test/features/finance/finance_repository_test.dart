import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:usahaflow/core/constants/app_constants.dart';
import 'package:usahaflow/core/database/app_database.dart';
import 'package:usahaflow/core/database/database_schema.dart';
import 'package:usahaflow/core/exceptions/app_exception.dart';
import 'package:usahaflow/core/services/audit_log_service.dart';
import 'package:usahaflow/features/cashier/domain/entities/cart_models.dart';
import 'package:usahaflow/features/finance/data/repositories/finance_repository.dart';
import 'package:usahaflow/features/products/data/repositories/product_repository.dart';
import 'package:usahaflow/features/products/domain/entities/product_form_input.dart';
import 'package:usahaflow/features/transactions/data/repositories/transaction_repository.dart';
import 'package:usahaflow/features/transactions/domain/entities/transaction_entities.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  late AppDatabase appDb;
  late FinanceRepository financeRepo;
  late ProductRepository productRepo;
  late TransactionRepository txnRepo;

  setUp(() {
    appDb = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    final audit = AuditLogService(appDb);
    financeRepo = FinanceRepository(appDatabase: appDb, auditLogService: audit);
    productRepo = ProductRepository(appDatabase: appDb, auditLogService: audit);
    txnRepo = TransactionRepository(appDatabase: appDb, auditLogService: audit);
  });

  tearDown(() async {
    await appDb.close();
  });

  test('pemisahan modal, kas, omzet, pajak, simulasi, pembelian persediaan, dan laba rugi', () async {
    final today = DateTime(2026, 12, 8, 10, 0);

    // 1. Setor modal awal Rp1.000.000 & tambah modal Rp500.000 & tarik Rp200.000
    await financeRepo.recordCapitalMovement(
      movementType: 'INITIAL',
      amount: 1000000,
      date: today,
    );
    await financeRepo.recordCapitalMovement(
      movementType: 'DEPOSIT',
      amount: 500000,
      date: today,
    );
    await financeRepo.recordCapitalMovement(
      movementType: 'WITHDRAWAL',
      amount: 200000,
      date: today,
    );

    final capitalSummary = await financeRepo.getCapitalSummary();
    expect(capitalSummary.netCapital, 1300000);

    // 2. Penjualan aktual: Bakso Jumbo (20.000, HPP 10.000) + Es Teh (5.000, HPP 2.000) + Pajak 10% (2.500) = 27.500
    final bakso = await productRepo.createProduct(
      const ProductFormInput(
        name: 'Bakso Jumbo',
        sellingPrice: 20000,
        hppAmount: 10000,
      ),
    );
    final esTeh = await productRepo.createProduct(
      const ProductFormInput(
        name: 'Es Teh',
        sellingPrice: 5000,
        hppAmount: 2000,
      ),
    );

    await txnRepo.checkout(
      CheckoutRequest(
        idempotencyKey: 'fin-real-1',
        items: <CheckoutItemInput>[
          CheckoutItemInput(productId: bakso.id, quantity: 1),
          CheckoutItemInput(productId: esTeh.id, quantity: 1),
        ],
        discountType: DiscountType.none,
        discountValue: 0,
        taxEnabled: true,
        taxLabel: 'Pajak',
        taxRateBps: 1000,
        paymentMethod: AppConstants.paymentMethodCash,
        amountReceived: 30000,
        isSimulation: false,
      ),
      now: today,
    );

    // 3. Penjualan SIMULASI QRIS (Rp22.000) — TIDAK BOLEH masuk omzet aktual atau saldo kas aktual
    await txnRepo.checkout(
      CheckoutRequest(
        idempotencyKey: 'fin-sim-1',
        items: <CheckoutItemInput>[
          CheckoutItemInput(productId: bakso.id, quantity: 1),
        ],
        discountType: DiscountType.none,
        discountValue: 0,
        taxEnabled: true,
        taxLabel: 'Pajak',
        taxRateBps: 1000,
        paymentMethod: AppConstants.paymentMethodQrisSimulation,
        amountReceived: 22000,
        isSimulation: true,
      ),
      now: today,
    );

    // 4. Pengeluaran operasional Rp5.000 (Gas) & Pendapatan lain Rp3.000
    await financeRepo.recordExpense(
      expenseCategoryId: 'exp-cat-default-1', // Gas
      amount: 5000,
      date: today,
      notes: 'Isi gas',
    );
    await financeRepo.recordOtherIncome(
      title: 'Jual kardus bekas',
      amount: 3000,
      date: today,
    );

    // 5. Pembelian persediaan bahan baku Rp100.000 (arus kas keluar PURCHASE — bukan biaya operasional)
    final db = await appDb.database;
    await db.insert(DatabaseTables.cashMovements, <String, Object?>{
      'id': 'cash-purchase-1',
      'movement_date': '2026-12-08',
      'direction': 'OUT',
      'source_type': 'PURCHASE',
      'source_id': 'po-1',
      'amount': 100000,
      'description': 'Beli daging bakso',
      'is_simulation': 0,
      'created_at': '2026-12-08T04:00:00.000Z',
    });

    final pl = await financeRepo.getProfitLossSummary(
      dateFrom: '2026-12-08',
      dateTo: '2026-12-08',
    );
    // Omzet hanya dari penjualan aktual (25.000), bukan modal, bukan pajak, bukan simulasi
    expect(pl.omzet, 25000);
    expect(pl.netSales, 25000);
    expect(pl.taxCollected, 2500);
    expect(pl.totalHpp, 12000);
    expect(pl.grossProfit, 13000);
    expect(pl.otherIncome, 3000);
    expect(
      pl.operationalExpenses,
      5000,
    ); // purchase 100.000 tidak dihitung ganda
    expect(pl.netProfit, 11000); // 13.000 + 3.000 - 5.000

    // Saldo kas aktual: 1.000.000 + 500.000 - 200.000 + 27.500 - 5.000 + 3.000 - 100.000 = 1.225.500
    final cashBalance = await financeRepo.getCashBalance();
    expect(cashBalance, 1225500);
    // Saldo kas berbeda dari laba bersih (1.225.500 != 11.000)
    expect(cashBalance, isNot(pl.netProfit));
  });

  test('CRUD kategori pengeluaran & proteksi kategori terpakai', () async {
    final defaults = await financeRepo.getExpenseCategories();
    expect(defaults.length, 9);

    final custom = await financeRepo.createExpenseCategory(name: 'Promosi');
    await financeRepo.updateExpenseCategory(
      id: custom.id,
      name: 'Iklan & Promosi',
    );

    final exp = await financeRepo.recordExpense(
      expenseCategoryId: custom.id,
      amount: 15000,
      date: DateTime(2026, 12, 8),
    );

    // Tidak boleh dihapus jika masih dipakai di expenses
    await expectLater(
      () => financeRepo.deleteExpenseCategory(custom.id),
      throwsA(isA<ValidationException>()),
    );

    // Setelah catatan pengeluaran dihapus, saldo kas kembali dan kategori bisa dihapus
    await financeRepo.deleteExpense(exp.id);
    expect(await financeRepo.getCashBalance(), 0);

    await financeRepo.deleteExpenseCategory(custom.id);
    final afterDelete = await financeRepo.getExpenseCategories();
    expect(afterDelete.length, 9);
  });
}
