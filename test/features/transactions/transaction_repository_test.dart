import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:usahaflow/core/constants/app_constants.dart';
import 'package:usahaflow/core/database/app_database.dart';
import 'package:usahaflow/core/database/database_schema.dart';
import 'package:usahaflow/core/exceptions/app_exception.dart';
import 'package:usahaflow/core/services/audit_log_service.dart';
import 'package:usahaflow/core/utils/fixed_point_math.dart';
import 'package:usahaflow/features/cashier/domain/entities/cart_models.dart';
import 'package:usahaflow/features/onboarding/domain/entities/business_profile.dart';
import 'package:usahaflow/features/payments/data/repositories/payment_session_repository.dart';
import 'package:usahaflow/features/products/data/repositories/product_repository.dart';
import 'package:usahaflow/features/products/domain/entities/product_form_input.dart';
import 'package:usahaflow/features/transactions/data/repositories/transaction_repository.dart';
import 'package:usahaflow/features/transactions/domain/entities/transaction_entities.dart';
import 'package:usahaflow/features/transactions/domain/services/receipt_service.dart';

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    await initializeDateFormatting('id_ID', null);
  });

  late AppDatabase appDb;
  late ProductRepository productRepo;
  late PaymentSessionRepository sessionRepo;
  late TransactionRepository txnRepo;

  setUp(() {
    appDb = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    final audit = AuditLogService(appDb);
    productRepo = ProductRepository(appDatabase: appDb, auditLogService: audit);
    sessionRepo = PaymentSessionRepository(
      appDatabase: appDb,
      auditLogService: audit,
    );
    txnRepo = TransactionRepository(appDatabase: appDb, auditLogService: audit);
  });

  tearDown(() async {
    await appDb.close();
  });

  test('checkout Cash aktual mengurangi stok DIRECT, mencatat kas, dan mencegah transaksi ganda', () async {
    final esTeh = await productRepo.createProduct(
      ProductFormInput(
        name: 'Es Teh',
        sellingPrice: 5000,
        hppAmount: 2000,
        unit: 'gelas',
        stockMode: AppConstants.stockModeDirect,
        stockQtyMilli: 10 * FixedPointMath.scale,
      ),
    );

    final detail = await txnRepo.checkout(
      CheckoutRequest(
        idempotencyKey: 'idem-cash-1',
        items: <CheckoutItemInput>[
          CheckoutItemInput(productId: esTeh.id, quantity: 3),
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
      now: DateTime(2026, 12, 8, 10, 30),
    );

    expect(detail.transaction.subtotal, 15000);
    expect(detail.transaction.taxAmount, 1500);
    expect(detail.transaction.grandTotal, 16500);
    expect(detail.transaction.totalHpp, 6000);
    expect(detail.transaction.grossProfit, 9000);
    expect(detail.transaction.isSimulation, isFalse);
    expect(detail.payment?.changeAmount, 3500);

    // Stok berkurang dari 10 menjadi 7
    final updatedProduct = await productRepo.getProductById(esTeh.id);
    expect(updatedProduct?.stockQtyMilli, 7 * FixedPointMath.scale);

    // Pencegahan transaksi ganda
    await expectLater(
      () => txnRepo.checkout(
        CheckoutRequest(
          idempotencyKey: 'idem-cash-1',
          items: <CheckoutItemInput>[
            CheckoutItemInput(productId: esTeh.id, quantity: 1),
          ],
          discountType: DiscountType.none,
          discountValue: 0,
          taxEnabled: false,
          taxLabel: 'Pajak',
          taxRateBps: 0,
          paymentMethod: AppConstants.paymentMethodCash,
          amountReceived: 5000,
          isSimulation: false,
        ),
      ),
      throwsA(isA<DuplicateTransactionException>()),
    );
  });

  test('checkout gagal & rollback penuh ketika stok bahan baku RECIPE tidak mencukupi', () async {
    final db = await appDb.database;
    const now = '2026-12-08T03:00:00.000Z';

    final product = await productRepo.createProduct(
      const ProductFormInput(
        name: 'Bakso Resep',
        sellingPrice: 20000,
        hppAmount: 10000,
        stockMode: AppConstants.stockModeRecipe,
      ),
    );

    await db.insert(DatabaseTables.ingredients, <String, Object?>{
      'id': 'ing-daging',
      'name': 'Daging Sapi',
      'base_unit': 'g',
      'stock_qty_milli': 150 * FixedPointMath.scale, // hanya 150g
      'min_stock_milli': 50 * FixedPointMath.scale,
      'last_unit_cost_milli': 120 * FixedPointMath.scale,
      'avg_unit_cost_milli': 120 * FixedPointMath.scale,
      'created_at': now,
      'updated_at': now,
    });
    await db.insert(DatabaseTables.productRecipes, <String, Object?>{
      'id': 'rec-1',
      'product_id': product.id,
      'ingredient_id': 'ing-daging',
      'quantity_base_milli': 100 * FixedPointMath.scale, // butuh 100g/porsi
      'input_unit': 'g',
      'input_quantity_milli': 100 * FixedPointMath.scale,
      'created_at': now,
      'updated_at': now,
    });

    // Beli 2 porsi (butuh 200g, stok 150g) -> harus gagal & rollback
    await expectLater(
      () => txnRepo.checkout(
        CheckoutRequest(
          idempotencyKey: 'idem-recipe-fail',
          items: <CheckoutItemInput>[
            CheckoutItemInput(productId: product.id, quantity: 2),
          ],
          discountType: DiscountType.none,
          discountValue: 0,
          taxEnabled: false,
          taxLabel: 'Pajak',
          taxRateBps: 0,
          paymentMethod: AppConstants.paymentMethodCash,
          amountReceived: 40000,
          isSimulation: false,
        ),
      ),
      throwsA(isA<InsufficientStockException>()),
    );

    expect(await db.query(DatabaseTables.transactions), isEmpty);
    expect(await db.query(DatabaseTables.payments), isEmpty);
    expect(await db.query(DatabaseTables.cashMovements), isEmpty);
  });

  test('QRIS Simulasi: generate, regenerate, cancel, sukses terpisah dari aktual & tidak kurangi stok', () async {
    final air = await productRepo.createProduct(
      ProductFormInput(
        name: 'Air Mineral',
        sellingPrice: 4000,
        hppAmount: 2000,
        stockMode: AppConstants.stockModeDirect,
        stockQtyMilli: 10 * FixedPointMath.scale,
      ),
    );

    final s1 = await sessionRepo.createSession(amount: 4400);
    expect(s1.status, AppConstants.statusPending);
    expect(s1.qrPayload, startsWith('USAHAFLOW-DEMO|TXN:'));

    final s2 = await sessionRepo.regenerateSession(
      previousSessionId: s1.id,
      amount: 4400,
    );
    expect(s2.id, isNot(s1.id));
    expect(s2.nonce, isNot(s1.nonce));
    expect(
      (await sessionRepo.getSessionById(s1.id))?.status,
      AppConstants.statusCancelled,
    );

    final s3 = await sessionRepo.createSession(amount: 4400);
    await sessionRepo.cancelSession(s3.id);
    expect(
      (await sessionRepo.getSessionById(s3.id))?.status,
      AppConstants.statusCancelled,
    );

    final detail = await txnRepo.checkout(
      CheckoutRequest(
        idempotencyKey: 'idem-qris-1',
        items: <CheckoutItemInput>[
          CheckoutItemInput(productId: air.id, quantity: 1),
        ],
        discountType: DiscountType.none,
        discountValue: 0,
        taxEnabled: true,
        taxLabel: 'Pajak',
        taxRateBps: 1000,
        paymentMethod: AppConstants.paymentMethodQrisSimulation,
        amountReceived: 4400,
        isSimulation: true,
        paymentSessionId: s2.id,
      ),
    );

    expect(detail.transaction.isSimulation, isTrue);
    expect(
      (await sessionRepo.getSessionById(s2.id))?.status,
      AppConstants.statusSuccess,
    );

    // Stok produk aktual tidak boleh berkurang akibat transaksi simulasi
    final afterSim = await productRepo.getProductById(air.id);
    expect(afterSim?.stockQtyMilli, 10 * FixedPointMath.scale);

    // Filter aktual tidak memuat transaksi simulasi
    final realTxns = await txnRepo.getTransactions(
      filter: const TransactionFilter(
        simulationFilter: SimulationFilter.realOnly,
      ),
    );
    expect(realTxns, isEmpty);

    final simTxns = await txnRepo.getTransactions(
      filter: const TransactionFilter(
        simulationFilter: SimulationFilter.simulationOnly,
      ),
    );
    expect(simTxns.length, 1);
  });

  test('Void & Retur mengembalikan stok aktual, membuat catatan pembalik, dan mencegah retur ganda', () async {
    final bakso = await productRepo.createProduct(
      ProductFormInput(
        name: 'Bakso Biasa',
        sellingPrice: 15000,
        hppAmount: 7500,
        stockMode: AppConstants.stockModeDirect,
        stockQtyMilli: 10 * FixedPointMath.scale,
      ),
    );

    final created = await txnRepo.checkout(
      CheckoutRequest(
        idempotencyKey: 'idem-void-1',
        items: <CheckoutItemInput>[
          CheckoutItemInput(productId: bakso.id, quantity: 2),
        ],
        discountType: DiscountType.none,
        discountValue: 0,
        taxEnabled: false,
        taxLabel: 'Pajak',
        taxRateBps: 0,
        paymentMethod: AppConstants.paymentMethodCash,
        amountReceived: 30000,
        isSimulation: false,
      ),
    );
    expect(
      (await productRepo.getProductById(bakso.id))?.stockQtyMilli,
      8 * FixedPointMath.scale,
    );

    final voided = await txnRepo.reverseTransaction(
      transactionId: created.transaction.id,
      reversalType: 'VOID',
      reason: 'Pelanggan membatalkan pesanan',
    );
    expect(voided.transaction.paymentStatus, AppConstants.statusVoided);
    expect(voided.payment?.status, 'REVERSED');
    expect(voided.reversal?.reversalType, 'VOID');
    expect(
      (await productRepo.getProductById(bakso.id))?.stockQtyMilli,
      10 * FixedPointMath.scale,
    );

    // Void/retur kedua harus ditolak
    await expectLater(
      () => txnRepo.reverseTransaction(
        transactionId: created.transaction.id,
        reversalType: 'RETURN',
        reason: 'Duplikat',
      ),
      throwsA(isA<ValidationException>()),
    );
  });

  test('ReceiptService menghasilkan file PDF struk yang valid', () async {
    final bakso = await productRepo.createProduct(
      const ProductFormInput(
        name: 'Bakso Jumbo',
        sellingPrice: 20000,
        hppAmount: 10000,
      ),
    );
    final detail = await txnRepo.checkout(
      CheckoutRequest(
        idempotencyKey: 'idem-pdf-1',
        items: <CheckoutItemInput>[
          CheckoutItemInput(productId: bakso.id, quantity: 1),
        ],
        discountType: DiscountType.none,
        discountValue: 0,
        taxEnabled: true,
        taxLabel: 'Pajak',
        taxRateBps: 1000,
        paymentMethod: AppConstants.paymentMethodCash,
        amountReceived: 25000,
        isSimulation: false,
      ),
    );

    const receiptService = ReceiptService();
    final pdfBytes = await receiptService.buildReceiptPdf(
      detail: detail,
      businessProfile: const BusinessProfile(
        id: 'biz-1',
        businessName: 'Bakso Nusantara',
        ownerName: 'Budi',
        businessType: 'Bakso',
        createdAt: '2026-12-08T00:00:00.000Z',
        updatedAt: '2026-12-08T00:00:00.000Z',
      ),
    );
    expect(pdfBytes.isNotEmpty, isTrue);
    expect(ascii.decode(pdfBytes.sublist(0, 4)), '%PDF');
  });
}
