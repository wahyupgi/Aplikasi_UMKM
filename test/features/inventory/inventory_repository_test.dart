import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:usahaflow/core/constants/app_constants.dart';
import 'package:usahaflow/core/constants/unit_constants.dart';
import 'package:usahaflow/core/database/app_database.dart';
import 'package:usahaflow/core/database/database_schema.dart';
import 'package:usahaflow/core/exceptions/app_exception.dart';
import 'package:usahaflow/core/services/audit_log_service.dart';
import 'package:usahaflow/core/utils/fixed_point_math.dart';
import 'package:usahaflow/features/cashier/domain/entities/cart_models.dart';
import 'package:usahaflow/features/finance/data/repositories/finance_repository.dart';
import 'package:usahaflow/features/inventory/data/repositories/inventory_repository.dart';
import 'package:usahaflow/features/inventory/domain/entities/inventory_entities.dart';
import 'package:usahaflow/features/products/data/repositories/product_repository.dart';
import 'package:usahaflow/features/products/domain/entities/product_form_input.dart';
import 'package:usahaflow/features/transactions/data/repositories/transaction_repository.dart';
import 'package:usahaflow/features/transactions/domain/entities/transaction_entities.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  late AppDatabase appDb;
  late InventoryRepository invRepo;
  late ProductRepository productRepo;
  late TransactionRepository txnRepo;
  late FinanceRepository financeRepo;

  setUp(() {
    appDb = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    final audit = AuditLogService(appDb);
    invRepo = InventoryRepository(appDatabase: appDb, auditLogService: audit);
    productRepo = ProductRepository(appDatabase: appDb, auditLogService: audit);
    txnRepo = TransactionRepository(appDatabase: appDb, auditLogService: audit);
    financeRepo = FinanceRepository(appDatabase: appDb, auditLogService: audit);
  });

  tearDown(() async {
    await appDb.close();
  });

  test('pembelian bahan baku mengonversi satuan, menghitung WAC, dan tidak double-counting di pengeluaran', () async {
    final supplier = await invRepo.createSupplier(name: 'Pasar Induk');
    final daging = await invRepo.createIngredient(
      name: 'Daging Sapi',
      baseUnit: UnitConstants.gram,
      minStockMilli: 500 * FixedPointMath.scale,
      defaultSupplierId: supplier.id,
    );

    // Pembelian 1: 1 kg (1000 g) seharga Rp100.000 -> WAC = Rp100/g
    await invRepo.recordPurchase(
      supplierId: supplier.id,
      purchaseDate: DateTime(2026, 12, 8),
      items: <PurchaseItemInput>[
        PurchaseItemInput(
          ingredientId: daging.id,
          inputQuantityMilli: 1 * FixedPointMath.scale,
          inputUnit: UnitConstants.kilogram,
          totalCost: 100000,
        ),
      ],
    );

    var after1 = await invRepo.getIngredientById(daging.id);
    expect(after1?.stockQtyMilli, 1000 * FixedPointMath.scale);
    expect(after1?.avgUnitCostMilli, 100 * FixedPointMath.scale);

    // Pembelian 2: 1 kg (1000 g) seharga Rp140.000 -> total 2000 g nilai Rp240.000 -> WAC = Rp120/g
    await invRepo.recordPurchase(
      supplierId: supplier.id,
      purchaseDate: DateTime(2026, 12, 8),
      items: <PurchaseItemInput>[
        PurchaseItemInput(
          ingredientId: daging.id,
          inputQuantityMilli: 1 * FixedPointMath.scale,
          inputUnit: UnitConstants.kilogram,
          totalCost: 140000,
        ),
      ],
    );

    var after2 = await invRepo.getIngredientById(daging.id);
    expect(after2?.stockQtyMilli, 2000 * FixedPointMath.scale);
    expect(after2?.avgUnitCostMilli, 120 * FixedPointMath.scale);

    // Satuan tidak cocok (liter untuk bahan gram) harus ditolak
    await expectLater(
      () => invRepo.recordPurchase(
        purchaseDate: DateTime(2026, 12, 8),
        items: <PurchaseItemInput>[
          PurchaseItemInput(
            ingredientId: daging.id,
            inputQuantityMilli: 1 * FixedPointMath.scale,
            inputUnit: UnitConstants.liter,
            totalCost: 10000,
          ),
        ],
      ),
      throwsA(isA<ValidationException>()),
    );

    // Arus kas mencatat PURCHASE keluar Rp240.000, tetapi biaya operasional = 0 (anti double-counting)
    expect(await financeRepo.getCashBalance(), -240000);
    final pl = await financeRepo.getProfitLossSummary();
    expect(pl.operationalExpenses, 0);
  });

  test('penyesuaian stok bahan & proteksi stok tidak boleh negatif', () async {
    final gula = await invRepo.createIngredient(
      name: 'Gula Pasir',
      baseUnit: UnitConstants.gram,
      initialStockMilli: 500 * FixedPointMath.scale,
    );

    await invRepo.adjustIngredientStock(
      ingredientId: gula.id,
      inputQuantityMilli: 200 * FixedPointMath.scale,
      inputUnit: UnitConstants.gram,
      isAddition: false,
      notes: 'Tumpah',
    );
    expect(
      (await invRepo.getIngredientById(gula.id))?.stockQtyMilli,
      300 * FixedPointMath.scale,
    );

    await expectLater(
      () => invRepo.adjustIngredientStock(
        ingredientId: gula.id,
        inputQuantityMilli: 500 * FixedPointMath.scale,
        inputUnit: UnitConstants.gram,
        isAddition: false,
      ),
      throwsA(isA<InsufficientStockException>()),
    );
  });

  test('resep Bakso Jumbo (HPP Rp10.000), update otomatis saat WAC berubah, dan transaksi resep hanya kurangi bahan aktual', () async {
    final baksoBesar = await invRepo.createIngredient(
      name: 'Pentol Bakso Jumbo',
      baseUnit: UnitConstants.pcs,
      initialStockMilli: 20 * FixedPointMath.scale,
      initialUnitCostMilli: 5000 * FixedPointMath.scale,
    );
    final baksoKecil = await invRepo.createIngredient(
      name: 'Pentol Bakso Kecil',
      baseUnit: UnitConstants.pcs,
      initialStockMilli: 40 * FixedPointMath.scale,
      initialUnitCostMilli: 1000 * FixedPointMath.scale,
    );
    final mie = await invRepo.createIngredient(
      name: 'Mie & Bihun',
      baseUnit: UnitConstants.portion,
      initialStockMilli: 20 * FixedPointMath.scale,
      initialUnitCostMilli: 1000 * FixedPointMath.scale,
    );
    final kuah = await invRepo.createIngredient(
      name: 'Kuah & Bumbu',
      baseUnit: UnitConstants.portion,
      initialStockMilli: 20 * FixedPointMath.scale,
      initialUnitCostMilli: 1500 * FixedPointMath.scale,
    );
    final sayur = await invRepo.createIngredient(
      name: 'Sayuran',
      baseUnit: UnitConstants.portion,
      initialStockMilli: 20 * FixedPointMath.scale,
      initialUnitCostMilli: 500 * FixedPointMath.scale,
    );

    final baksoJumbo = await productRepo.createProduct(
      const ProductFormInput(
        name: 'Bakso Jumbo',
        sellingPrice: 20000,
        hppMethod: AppConstants.hppMethodRecipe,
        stockMode: AppConstants.stockModeRecipe,
      ),
    );

    // Contoh resep Bagian 11: 5000 + 2000 + 1000 + 1500 + 500 = Rp10.000
    final hpp = await invRepo.saveProductRecipe(
      productId: baksoJumbo.id,
      lines: <RecipeLineInput>[
        RecipeLineInput(
          ingredientId: baksoBesar.id,
          inputQuantityMilli: 1 * FixedPointMath.scale,
          inputUnit: UnitConstants.pcs,
        ),
        RecipeLineInput(
          ingredientId: baksoKecil.id,
          inputQuantityMilli: 2 * FixedPointMath.scale,
          inputUnit: UnitConstants.pcs,
        ),
        RecipeLineInput(
          ingredientId: mie.id,
          inputQuantityMilli: 1 * FixedPointMath.scale,
          inputUnit: UnitConstants.portion,
        ),
        RecipeLineInput(
          ingredientId: kuah.id,
          inputQuantityMilli: 1 * FixedPointMath.scale,
          inputUnit: UnitConstants.portion,
        ),
        RecipeLineInput(
          ingredientId: sayur.id,
          inputQuantityMilli: 1 * FixedPointMath.scale,
          inputUnit: UnitConstants.portion,
        ),
      ],
    );
    expect(hpp, 10000);
    expect((await productRepo.getProductById(baksoJumbo.id))?.hppAmount, 10000);

    // Jual 2 porsi aktual (Cash) -> bahan berkurang, transaksi simpan snapshot HPP Rp10.000
    final realTxn = await txnRepo.checkout(
      CheckoutRequest(
        idempotencyKey: 'inv-real-1',
        items: <CheckoutItemInput>[
          CheckoutItemInput(productId: baksoJumbo.id, quantity: 2),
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
    );
    expect(realTxn.transaction.totalHpp, 20000);
    expect(
      (await invRepo.getIngredientById(baksoBesar.id))?.stockQtyMilli,
      18 * FixedPointMath.scale,
    );
    expect(
      (await invRepo.getIngredientById(baksoKecil.id))?.stockQtyMilli,
      36 * FixedPointMath.scale,
    );

    // Transaksi SIMULASI QRIS tidak boleh mengurangi stok bahan baku aktual
    await txnRepo.checkout(
      CheckoutRequest(
        idempotencyKey: 'inv-sim-1',
        items: <CheckoutItemInput>[
          CheckoutItemInput(productId: baksoJumbo.id, quantity: 5),
        ],
        discountType: DiscountType.none,
        discountValue: 0,
        taxEnabled: false,
        taxLabel: 'Pajak',
        taxRateBps: 0,
        paymentMethod: AppConstants.paymentMethodQrisSimulation,
        amountReceived: 100000,
        isSimulation: true,
      ),
    );
    expect(
      (await invRepo.getIngredientById(baksoBesar.id))?.stockQtyMilli,
      18 * FixedPointMath.scale,
    );

    // Beli pentol bakso besar dengan harga lebih mahal -> WAC naik -> HPP produk otomatis update,
    // tetapi snapshot histori transaksi lama (realTxn) tetap Rp10.000!
    await invRepo.recordPurchase(
      purchaseDate: DateTime(2026, 12, 8),
      items: <PurchaseItemInput>[
        PurchaseItemInput(
          ingredientId: baksoBesar.id,
          inputQuantityMilli: 18 * FixedPointMath.scale,
          inputUnit: UnitConstants.pcs,
          totalCost: 126000, // @7000 -> WAC (18*5000 + 18*7000)/36 = 6000
        ),
      ],
    );
    // HPP baru Bakso Jumbo: 6000 + 2000 + 1000 + 1500 + 500 = 11.000
    expect((await productRepo.getProductById(baksoJumbo.id))?.hppAmount, 11000);

    final db = await appDb.database;
    final histItems = await db.query(
      DatabaseTables.transactionItems,
      where: 'transaction_id = ?',
      whereArgs: <Object?>[realTxn.transaction.id],
    );
    expect(histItems.single['hpp_snapshot'], 10000);
  });
}
