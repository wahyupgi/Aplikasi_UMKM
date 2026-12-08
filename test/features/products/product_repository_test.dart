import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:usahaflow/core/constants/app_constants.dart';
import 'package:usahaflow/core/database/app_database.dart';
import 'package:usahaflow/core/database/database_schema.dart';
import 'package:usahaflow/core/exceptions/app_exception.dart';
import 'package:usahaflow/core/services/audit_log_service.dart';
import 'package:usahaflow/core/utils/fixed_point_math.dart';
import 'package:usahaflow/features/products/data/repositories/category_repository.dart';
import 'package:usahaflow/features/products/data/repositories/product_repository.dart';
import 'package:usahaflow/features/products/domain/entities/product_form_input.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  late AppDatabase appDb;
  late CategoryRepository categoryRepo;
  late ProductRepository productRepo;

  setUp(() {
    appDb = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    final audit = AuditLogService(appDb);
    categoryRepo = CategoryRepository(
      appDatabase: appDb,
      auditLogService: audit,
    );
    productRepo = ProductRepository(appDatabase: appDb, auditLogService: audit);
  });

  tearDown(() async {
    await appDb.close();
  });

  test(
    'CRUD kategori beserta proteksi kategori yang masih digunakan',
    () async {
      final food = await categoryRepo.createCategory(name: 'Makanan');
      await expectLater(
        () => categoryRepo.createCategory(name: 'makanan'),
        throwsA(isA<ValidationException>()),
      );

      final product = await productRepo.createProduct(
        ProductFormInput(
          name: 'Bakso Urat',
          categoryId: food.id,
          sellingPrice: 18000,
          hppAmount: 9000,
        ),
      );

      // Kategori yang punya produk tidak boleh dihapus
      await expectLater(
        () => categoryRepo.deleteCategory(food.id),
        throwsA(isA<ValidationException>()),
      );

      await categoryRepo.updateCategory(id: food.id, name: 'Bakso & Mie');
      final cats = await categoryRepo.getCategories();
      expect(cats.single.name, 'Bakso & Mie');
      expect(cats.single.productCount, 1);

      // Setelah produk dihapus (belum pernah transaksi), kategori boleh dihapus
      await productRepo.deleteProductPermanent(product.id);
      await categoryRepo.deleteCategory(food.id);
      expect(await categoryRepo.getCategories(), isEmpty);
    },
  );

  test('CRUD produk, filter kategori, pencarian, stok awal DIRECT, dan soft-disable', () async {
    final catDrink = await categoryRepo.createCategory(name: 'Minuman');
    final catSnack = await categoryRepo.createCategory(name: 'Cemilan');

    final esTeh = await productRepo.createProduct(
      ProductFormInput(
        name: 'Es Teh Manis',
        categoryId: catDrink.id,
        sellingPrice: 5000,
        hppAmount: 2000,
        unit: 'gelas',
        stockMode: AppConstants.stockModeDirect,
        stockQtyMilli: 20 * FixedPointMath.scale,
        minStockMilli: 5 * FixedPointMath.scale,
      ),
    );
    await productRepo.createProduct(
      ProductFormInput(
        name: 'Kerupuk',
        categoryId: catSnack.id,
        sellingPrice: 3000,
        hppAmount: 1500,
        unit: 'bungkus',
      ),
    );

    // Stok awal tercatat di stock_movements
    final db = await appDb.database;
    final movements = await db.query(
      DatabaseTables.stockMovements,
      where: 'product_id = ?',
      whereArgs: <Object?>[esTeh.id],
    );
    expect(movements.length, 1);
    expect(movements.first['movement_type'], 'INITIAL');
    expect(movements.first['quantity_delta_milli'], 20000);

    // Pencarian & filter kategori
    final filteredByCat = await productRepo.getProducts(
      categoryId: catDrink.id,
    );
    expect(filteredByCat.length, 1);
    expect(filteredByCat.first.name, 'Es Teh Manis');

    final searched = await productRepo.getProducts(searchQuery: 'kerupuk');
    expect(searched.length, 1);
    expect(searched.first.name, 'Kerupuk');

    // Nonaktifkan produk
    await productRepo.setProductActive(esTeh.id, false);
    final activeOnly = await productRepo.getProducts();
    expect(activeOnly.length, 1);
    final withInactive = await productRepo.getProducts(includeInactive: true);
    expect(withInactive.length, 2);
  });

  test('produk dengan riwayat transaksi dilarang dihapus permanen & perubahan harga tidak mengubah transaksi lama', () async {
    final product = await productRepo.createProduct(
      const ProductFormInput(
        name: 'Bakso Jumbo',
        sellingPrice: 20000,
        hppAmount: 10000,
      ),
    );

    final db = await appDb.database;
    const now = '2026-12-08T03:00:00.000Z';
    await db.insert(DatabaseTables.transactions, <String, Object?>{
      'id': 'txn-hist-1',
      'transaction_number': 'TRX-20261208-0001',
      'idempotency_key': 'idem-hist-1',
      'business_date': '2026-12-08',
      'subtotal': 20000,
      'discount_amount': 0,
      'net_sales': 20000,
      'tax_enabled': 0,
      'tax_rate_bps': 0,
      'tax_amount': 0,
      'grand_total': 20000,
      'total_hpp': 10000,
      'gross_profit': 10000,
      'payment_method': 'CASH',
      'payment_status': 'PAID',
      'is_simulation': 0,
      'created_at': now,
      'updated_at': now,
    });
    await db.insert(DatabaseTables.transactionItems, <String, Object?>{
      'id': 'item-hist-1',
      'transaction_id': 'txn-hist-1',
      'product_id': product.id,
      'product_name_snapshot': product.name,
      'unit_snapshot': product.unit,
      'stock_mode_snapshot': product.stockMode,
      'selling_price_snapshot': 20000,
      'hpp_snapshot': 10000,
      'quantity': 1,
      'line_subtotal': 20000,
      'line_hpp': 10000,
      'created_at': now,
    });

    expect(await productRepo.hasTransactionHistory(product.id), isTrue);

    // Tidak boleh dihapus permanen
    await expectLater(
      () => productRepo.deleteProductPermanent(product.id),
      throwsA(isA<ValidationException>()),
    );

    // Update harga produk tidak mengubah snapshot transaksi lama
    await productRepo.updateProduct(
      product.id,
      const ProductFormInput(
        name: 'Bakso Jumbo Spesial',
        sellingPrice: 25000,
        hppAmount: 12000,
      ),
    );

    final items = await db.query(
      DatabaseTables.transactionItems,
      where: 'id = ?',
      whereArgs: const <Object?>['item-hist-1'],
    );
    expect(items.single['product_name_snapshot'], 'Bakso Jumbo');
    expect(items.single['selling_price_snapshot'], 20000);
    expect(items.single['hpp_snapshot'], 10000);
  });
}
