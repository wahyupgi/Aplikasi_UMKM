import '../../../../core/constants/app_constants.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_schema.dart';
import '../../../../core/database/database_seeder.dart';
import '../../../../core/exceptions/app_exception.dart';
import '../../../../core/services/audit_log_service.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/utils/id_generator.dart';
import '../../domain/entities/product_entity.dart';
import '../../domain/entities/product_form_input.dart';

/// Repository CRUD produk, pencarian, filter, dan proteksi riwayat transaksi.
class ProductRepository {
  ProductRepository({
    required this._appDatabase,
    required this._auditLogService,
  });

  final AppDatabase _appDatabase;
  final AuditLogService _auditLogService;

  Future<List<ProductEntity>> getProducts({
    String? searchQuery,
    String? categoryId,
    bool includeInactive = false,
  }) async {
    final db = await _appDatabase.database;
    final conditions = <String>[];
    final args = <Object?>[];

    if (!includeInactive) {
      conditions.add('p.is_active = 1');
    }
    if (categoryId != null && categoryId.isNotEmpty) {
      conditions.add('p.category_id = ?');
      args.add(categoryId);
    }
    final trimmedSearch = searchQuery?.trim() ?? '';
    if (trimmedSearch.isNotEmpty) {
      conditions.add(
        '(LOWER(p.name) LIKE ? OR LOWER(COALESCE(p.sku, \'\')) LIKE ?)',
      );
      final pattern = '%${trimmedSearch.toLowerCase()}%';
      args.add(pattern);
      args.add(pattern);
    }

    final whereClause = conditions.isEmpty
        ? ''
        : 'WHERE ${conditions.join(' AND ')}';

    final rows = await db.rawQuery('''
      SELECT
        p.*,
        c.name AS category_name
      FROM ${DatabaseTables.products} p
      LEFT JOIN ${DatabaseTables.categories} c ON c.id = p.category_id
      $whereClause
      ORDER BY p.is_active DESC, LOWER(p.name) ASC
    ''', args);

    return rows.map(ProductEntity.fromMap).toList();
  }

  Future<ProductEntity?> getProductById(String id) async {
    final db = await _appDatabase.database;
    final rows = await db.rawQuery(
      '''
      SELECT
        p.*,
        c.name AS category_name
      FROM ${DatabaseTables.products} p
      LEFT JOIN ${DatabaseTables.categories} c ON c.id = p.category_id
      WHERE p.id = ?
      LIMIT 1
    ''',
      <Object?>[id],
    );
    if (rows.isEmpty) return null;
    return ProductEntity.fromMap(rows.first);
  }

  Future<bool> hasTransactionHistory(String productId) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      DatabaseTables.transactionItems,
      columns: const <String>['id'],
      where: 'product_id = ?',
      whereArgs: <Object?>[productId],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<ProductEntity> createProduct(ProductFormInput input) async {
    _validateInput(input);
    final now = DateFormatter.nowIsoUtc();
    final id = IdGenerator.newUuid();
    final isDirect = input.stockMode == AppConstants.stockModeDirect;
    final initialStockMilli = isDirect ? input.stockQtyMilli : 0;
    final minStockMilli = isDirect ? input.minStockMilli : 0;

    await _appDatabase.runInTransaction((txn) async {
      await txn.insert(DatabaseTables.products, <String, Object?>{
        'id': id,
        'category_id': _nullIfBlank(input.categoryId),
        'name': input.name.trim(),
        'sku': _nullIfBlank(input.sku),
        'image_path': _nullIfBlank(input.imagePath),
        'selling_price': input.sellingPrice,
        'hpp_amount': input.hppAmount,
        'hpp_method': input.hppMethod,
        'unit': input.unit.trim().isEmpty ? 'porsi' : input.unit.trim(),
        'description': _nullIfBlank(input.description),
        'stock_mode': input.stockMode,
        'stock_qty_milli': initialStockMilli,
        'min_stock_milli': minStockMilli,
        'is_active': input.isActive ? 1 : 0,
        'is_available': input.isAvailable ? 1 : 0,
        'is_demo': 0,
        'created_at': now,
        'updated_at': now,
      });

      if (isDirect && initialStockMilli > 0) {
        await txn.insert(DatabaseTables.stockMovements, <String, Object?>{
          'id': IdGenerator.newUuid(),
          'item_type': 'PRODUCT',
          'product_id': id,
          'ingredient_id': null,
          'movement_type': 'INITIAL',
          'quantity_delta_milli': initialStockMilli,
          'balance_after_milli': initialStockMilli,
          'unit_cost_milli': input.hppAmount * AppConstants.fixedPointScale,
          'reference_type': 'MANUAL',
          'reference_id': id,
          'notes': 'Stok awal produk',
          'created_at': now,
        });
      }

      await _auditLogService.log(
        action: 'PRODUCT_CREATED',
        entityType: 'PRODUCT',
        entityId: id,
        summary: 'Produk "${input.name.trim()}" ditambahkan',
        executor: txn,
      );
    });

    final created = await getProductById(id);
    if (created == null) {
      throw const DatabaseException('Gagal memuat produk setelah disimpan');
    }
    return created;
  }

  Future<ProductEntity> updateProduct(String id, ProductFormInput input) async {
    _validateInput(input);
    final now = DateFormatter.nowIsoUtc();

    await _appDatabase.runInTransaction((txn) async {
      final existingRows = await txn.query(
        DatabaseTables.products,
        where: 'id = ?',
        whereArgs: <Object?>[id],
        limit: 1,
      );
      if (existingRows.isEmpty) {
        throw const ValidationException('Produk tidak ditemukan');
      }
      final existing = ProductEntity.fromMap(existingRows.first);
      final isDirect = input.stockMode == AppConstants.stockModeDirect;
      final newStockMilli = isDirect ? input.stockQtyMilli : 0;
      final newMinStockMilli = isDirect ? input.minStockMilli : 0;

      // Perubahan master produk tidak pernah mengubah snapshot pada transaction_items.
      await txn.update(
        DatabaseTables.products,
        <String, Object?>{
          'category_id': _nullIfBlank(input.categoryId),
          'name': input.name.trim(),
          'sku': _nullIfBlank(input.sku),
          'image_path': _nullIfBlank(input.imagePath),
          'selling_price': input.sellingPrice,
          'hpp_amount': input.hppAmount,
          'hpp_method': input.hppMethod,
          'unit': input.unit.trim().isEmpty ? 'porsi' : input.unit.trim(),
          'description': _nullIfBlank(input.description),
          'stock_mode': input.stockMode,
          'stock_qty_milli': newStockMilli,
          'min_stock_milli': newMinStockMilli,
          'is_active': input.isActive ? 1 : 0,
          'is_available': input.isAvailable ? 1 : 0,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );

      if (isDirect && newStockMilli != existing.stockQtyMilli) {
        final delta = newStockMilli - existing.stockQtyMilli;
        await txn.insert(DatabaseTables.stockMovements, <String, Object?>{
          'id': IdGenerator.newUuid(),
          'item_type': 'PRODUCT',
          'product_id': id,
          'ingredient_id': null,
          'movement_type': delta > 0 ? 'ADJUSTMENT_IN' : 'ADJUSTMENT_OUT',
          'quantity_delta_milli': delta,
          'balance_after_milli': newStockMilli,
          'unit_cost_milli': input.hppAmount * AppConstants.fixedPointScale,
          'reference_type': 'MANUAL',
          'reference_id': id,
          'notes': 'Penyesuaian stok produk',
          'created_at': now,
        });
      }

      await _auditLogService.log(
        action: 'PRODUCT_UPDATED',
        entityType: 'PRODUCT',
        entityId: id,
        summary: 'Produk "${input.name.trim()}" diperbarui',
        executor: txn,
      );
    });

    final updated = await getProductById(id);
    if (updated == null) {
      throw const DatabaseException('Gagal memuat produk setelah diperbarui');
    }
    return updated;
  }

  Future<void> setProductActive(String id, bool isActive) async {
    final db = await _appDatabase.database;
    final affected = await db.update(
      DatabaseTables.products,
      <String, Object?>{
        'is_active': isActive ? 1 : 0,
        'updated_at': DateFormatter.nowIsoUtc(),
      },
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
    if (affected == 0) {
      throw const ValidationException('Produk tidak ditemukan');
    }
    await _auditLogService.log(
      action: isActive ? 'PRODUCT_ACTIVATED' : 'PRODUCT_DEACTIVATED',
      entityType: 'PRODUCT',
      entityId: id,
      summary: isActive ? 'Produk diaktifkan' : 'Produk dinonaktifkan',
    );
  }

  Future<void> setProductAvailable(String id, bool isAvailable) async {
    final db = await _appDatabase.database;
    final affected = await db.update(
      DatabaseTables.products,
      <String, Object?>{
        'is_available': isAvailable ? 1 : 0,
        'updated_at': DateFormatter.nowIsoUtc(),
      },
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
    if (affected == 0) {
      throw const ValidationException('Produk tidak ditemukan');
    }
  }

  /// Menghapus produk permanen hanya jika belum pernah memiliki riwayat transaksi.
  Future<String?> deleteProductPermanent(String id) async {
    String? imagePathToDelete;

    await _appDatabase.runInTransaction((txn) async {
      final txnRef = await txn.query(
        DatabaseTables.transactionItems,
        columns: const <String>['id'],
        where: 'product_id = ?',
        whereArgs: <Object?>[id],
        limit: 1,
      );
      if (txnRef.isNotEmpty) {
        throw const ValidationException(
          'Produk sudah memiliki riwayat transaksi dan tidak boleh dihapus permanen. Nonaktifkan produk sebagai gantinya.',
        );
      }

      final productRows = await txn.query(
        DatabaseTables.products,
        columns: const <String>['id', 'name', 'image_path'],
        where: 'id = ?',
        whereArgs: <Object?>[id],
        limit: 1,
      );
      if (productRows.isEmpty) {
        throw const ValidationException('Produk tidak ditemukan');
      }

      final productName = productRows.first['name'] as String;
      imagePathToDelete = productRows.first['image_path'] as String?;

      await txn.delete(
        DatabaseTables.stockMovements,
        where: 'product_id = ?',
        whereArgs: <Object?>[id],
      );
      await txn.delete(
        DatabaseTables.productRecipes,
        where: 'product_id = ?',
        whereArgs: <Object?>[id],
      );
      await txn.delete(
        DatabaseTables.products,
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );

      await _auditLogService.log(
        action: 'PRODUCT_DELETED',
        entityType: 'PRODUCT',
        entityId: id,
        summary: 'Produk "$productName" dihapus permanen',
        executor: txn,
      );
    });

    return imagePathToDelete;
  }

  Future<void> loadDemoProducts() async {
    await _appDatabase.runInTransaction((txn) async {
      await DatabaseSeeder.seedDemoData(txn);
      await _auditLogService.log(
        action: 'DEMO_DATA_LOADED',
        entityType: 'PRODUCT',
        summary: '6 produk contoh dimuat secara opsional',
        executor: txn,
      );
    });
  }

  static void _validateInput(ProductFormInput input) {
    if (input.name.trim().isEmpty) {
      throw const ValidationException('Nama produk wajib diisi');
    }
    if (input.sellingPrice < 0) {
      throw const ValidationException('Harga jual tidak boleh negatif');
    }
    if (input.hppAmount < 0) {
      throw const ValidationException('HPP produk tidak boleh negatif');
    }
    if (input.stockQtyMilli < 0 || input.minStockMilli < 0) {
      throw const ValidationException('Jumlah stok tidak boleh negatif');
    }
  }

  static String? _nullIfBlank(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    return value.trim();
  }
}
