import 'package:sqflite/sqflite.dart' show Transaction;

import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/unit_constants.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_schema.dart';
import '../../../../core/exceptions/app_exception.dart';
import '../../../../core/services/audit_log_service.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/utils/fixed_point_math.dart';
import '../../../../core/utils/id_generator.dart';
import '../../domain/entities/inventory_entities.dart';

/// Repository manajemen bahan baku, supplier, pembelian (WAC),
/// pergerakan stok, dan resep produk (HPP otomatis).
class InventoryRepository {
  InventoryRepository({
    required this._appDatabase,
    required this._auditLogService,
  });

  final AppDatabase _appDatabase;
  final AuditLogService _auditLogService;

  // --- SUPPLIERS ---

  Future<List<SupplierEntity>> getSuppliers({
    bool includeInactive = false,
  }) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      DatabaseTables.suppliers,
      where: includeInactive ? null : 'is_active = 1',
      orderBy: 'LOWER(name) ASC',
    );
    return rows.map(SupplierEntity.fromMap).toList();
  }

  Future<SupplierEntity> createSupplier({
    required String name,
    String? phone,
    String? address,
    String? notes,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const ValidationException('Nama supplier wajib diisi');
    }

    final db = await _appDatabase.database;
    final id = IdGenerator.newUuid();
    final isoNow = DateFormatter.nowIsoUtc();
    final map = <String, Object?>{
      'id': id,
      'name': trimmed,
      'phone': _nullIfBlank(phone),
      'address': _nullIfBlank(address),
      'notes': _nullIfBlank(notes),
      'is_active': 1,
      'created_at': isoNow,
      'updated_at': isoNow,
    };
    await db.insert(DatabaseTables.suppliers, map);
    await _auditLogService.log(
      action: 'SUPPLIER_CREATED',
      entityType: 'SUPPLIER',
      entityId: id,
      summary: 'Supplier "$trimmed" ditambahkan',
    );
    return SupplierEntity.fromMap(map);
  }

  Future<void> updateSupplier({
    required String id,
    required String name,
    String? phone,
    String? address,
    String? notes,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const ValidationException('Nama supplier wajib diisi');
    }
    final db = await _appDatabase.database;
    final updated = await db.update(
      DatabaseTables.suppliers,
      <String, Object?>{
        'name': trimmed,
        'phone': _nullIfBlank(phone),
        'address': _nullIfBlank(address),
        'notes': _nullIfBlank(notes),
        'updated_at': DateFormatter.nowIsoUtc(),
      },
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
    if (updated == 0) {
      throw const ValidationException('Supplier tidak ditemukan');
    }
  }

  Future<void> deleteSupplier(String id) async {
    final db = await _appDatabase.database;
    final deleted = await db.delete(
      DatabaseTables.suppliers,
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
    if (deleted == 0) {
      throw const ValidationException('Supplier tidak ditemukan');
    }
  }

  // --- INGREDIENTS ---

  Future<List<IngredientEntity>> getIngredients({
    String? searchQuery,
    bool lowStockOnly = false,
    bool includeInactive = false,
  }) async {
    final db = await _appDatabase.database;
    final conditions = <String>[];
    final args = <Object?>[];

    if (!includeInactive) {
      conditions.add('i.is_active = 1');
    }
    if (lowStockOnly) {
      conditions.add(
        '(i.stock_qty_milli <= 0 OR (i.min_stock_milli > 0 AND i.stock_qty_milli <= i.min_stock_milli))',
      );
    }
    final trimmedSearch = searchQuery?.trim() ?? '';
    if (trimmedSearch.isNotEmpty) {
      conditions.add('LOWER(i.name) LIKE ?');
      args.add('%${trimmedSearch.toLowerCase()}%');
    }

    final whereClause = conditions.isEmpty
        ? ''
        : 'WHERE ${conditions.join(' AND ')}';

    final rows = await db.rawQuery('''
      SELECT
        i.*,
        s.name AS supplier_name
      FROM ${DatabaseTables.ingredients} i
      LEFT JOIN ${DatabaseTables.suppliers} s ON s.id = i.default_supplier_id
      $whereClause
      ORDER BY LOWER(i.name) ASC
    ''', args);
    return rows.map(IngredientEntity.fromMap).toList();
  }

  Future<IngredientEntity?> getIngredientById(String id) async {
    final db = await _appDatabase.database;
    final rows = await db.rawQuery(
      '''
      SELECT
        i.*,
        s.name AS supplier_name
      FROM ${DatabaseTables.ingredients} i
      LEFT JOIN ${DatabaseTables.suppliers} s ON s.id = i.default_supplier_id
      WHERE i.id = ?
      LIMIT 1
    ''',
      <Object?>[id],
    );
    if (rows.isEmpty) return null;
    return IngredientEntity.fromMap(rows.first);
  }

  Future<IngredientEntity> createIngredient({
    required String name,
    required String baseUnit,
    int initialStockMilli = 0,
    int minStockMilli = 0,
    int initialUnitCostMilli = 0,
    String? defaultSupplierId,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw const ValidationException('Nama bahan baku wajib diisi');
    }
    if (!UnitConstants.baseUnits.contains(baseUnit)) {
      throw const ValidationException('Satuan dasar bahan baku tidak valid');
    }
    if (initialStockMilli < 0 ||
        minStockMilli < 0 ||
        initialUnitCostMilli < 0) {
      throw const ValidationException(
        'Stok dan harga satuan tidak boleh negatif',
      );
    }

    final id = IdGenerator.newUuid();
    final isoNow = DateFormatter.nowIsoUtc();

    await _appDatabase.runInTransaction((txn) async {
      await txn.insert(DatabaseTables.ingredients, <String, Object?>{
        'id': id,
        'name': trimmedName,
        'base_unit': baseUnit,
        'stock_qty_milli': initialStockMilli,
        'min_stock_milli': minStockMilli,
        'last_unit_cost_milli': initialUnitCostMilli,
        'avg_unit_cost_milli': initialUnitCostMilli,
        'default_supplier_id': _nullIfBlank(defaultSupplierId),
        'last_purchased_at': initialStockMilli > 0 ? isoNow : null,
        'is_active': 1,
        'created_at': isoNow,
        'updated_at': isoNow,
      });

      if (initialStockMilli > 0) {
        await txn.insert(DatabaseTables.stockMovements, <String, Object?>{
          'id': IdGenerator.newUuid(),
          'item_type': 'INGREDIENT',
          'product_id': null,
          'ingredient_id': id,
          'movement_type': 'INITIAL',
          'quantity_delta_milli': initialStockMilli,
          'balance_after_milli': initialStockMilli,
          'unit_cost_milli': initialUnitCostMilli,
          'reference_type': 'MANUAL',
          'reference_id': id,
          'notes': 'Stok awal bahan baku',
          'created_at': isoNow,
        });
      }

      await _auditLogService.log(
        action: 'INGREDIENT_CREATED',
        entityType: 'INGREDIENT',
        entityId: id,
        summary: 'Bahan baku "$trimmedName" ($baseUnit) ditambahkan',
        executor: txn,
      );
    });

    final created = await getIngredientById(id);
    if (created == null) {
      throw const DatabaseException('Gagal memuat bahan baku setelah disimpan');
    }
    return created;
  }

  Future<IngredientEntity> updateIngredient({
    required String id,
    required String name,
    int? minStockMilli,
    String? defaultSupplierId,
    bool? isActive,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw const ValidationException('Nama bahan baku wajib diisi');
    }
    if (minStockMilli != null && minStockMilli < 0) {
      throw const ValidationException('Stok minimum tidak boleh negatif');
    }

    final db = await _appDatabase.database;
    final affected = await db.update(
      DatabaseTables.ingredients,
      <String, Object?>{
        'name': trimmedName,
        'min_stock_milli': ?minStockMilli,
        'default_supplier_id': _nullIfBlank(defaultSupplierId),
        if (isActive != null) 'is_active': isActive ? 1 : 0,
        'updated_at': DateFormatter.nowIsoUtc(),
      },
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
    if (affected == 0) {
      throw const ValidationException('Bahan baku tidak ditemukan');
    }

    final updated = await getIngredientById(id);
    if (updated == null) {
      throw const DatabaseException('Gagal memuat bahan baku');
    }
    return updated;
  }

  /// Menghapus bahan baku jika belum direferensikan; jika sudah dipakai di
  /// resep/pembelian/pergerakan stok, melakukan soft-deactivate.
  Future<bool> deleteOrDeactivateIngredient(String id) async {
    var hardDeleted = false;
    await _appDatabase.runInTransaction((txn) async {
      final recipeRefs = await txn.query(
        DatabaseTables.productRecipes,
        columns: const <String>['id'],
        where: 'ingredient_id = ?',
        whereArgs: <Object?>[id],
        limit: 1,
      );
      final purchaseRefs = await txn.query(
        DatabaseTables.purchaseItems,
        columns: const <String>['id'],
        where: 'ingredient_id = ?',
        whereArgs: <Object?>[id],
        limit: 1,
      );
      final moveRefs = await txn.query(
        DatabaseTables.stockMovements,
        columns: const <String>['id'],
        where: 'ingredient_id = ?',
        whereArgs: <Object?>[id],
        limit: 1,
      );

      final hasRefs =
          recipeRefs.isNotEmpty ||
          purchaseRefs.isNotEmpty ||
          moveRefs.isNotEmpty;

      if (hasRefs) {
        await txn.update(
          DatabaseTables.ingredients,
          <String, Object?>{
            'is_active': 0,
            'updated_at': DateFormatter.nowIsoUtc(),
          },
          where: 'id = ?',
          whereArgs: <Object?>[id],
        );
        hardDeleted = false;
      } else {
        await txn.delete(
          DatabaseTables.ingredients,
          where: 'id = ?',
          whereArgs: <Object?>[id],
        );
        hardDeleted = true;
      }
    });
    return hardDeleted;
  }

  // --- PURCHASES & WEIGHTED AVERAGE COST (WAC) ---

  Future<PurchaseEntity> recordPurchase({
    String? supplierId,
    required DateTime purchaseDate,
    required List<PurchaseItemInput> items,
    String? notes,
  }) async {
    if (items.isEmpty) {
      throw const ValidationException(
        'Daftar item pembelian tidak boleh kosong',
      );
    }

    final purchaseId = IdGenerator.newUuid();
    final purchaseDateIso = DateFormatter.toIsoDate(purchaseDate);
    final isoNow = DateFormatter.nowIsoUtc();
    final cleanSupplierId = _nullIfBlank(supplierId);
    final cleanNotes = _nullIfBlank(notes);
    late String purchaseNumber;
    var totalAmount = 0;

    await _appDatabase.runInTransaction((txn) async {
      final countRes = await txn.rawQuery(
        'SELECT COUNT(*) AS cnt FROM ${DatabaseTables.purchases} WHERE purchase_date = ?',
        <Object?>[purchaseDateIso],
      );
      final seq = ((countRes.first['cnt'] as int?) ?? 0) + 1;
      purchaseNumber = IdGenerator.formatPurchaseNumber(
        date: purchaseDate,
        sequence: seq,
      );

      for (final item in items) {
        if (item.inputQuantityMilli <= 0) {
          throw const ValidationException(
            'Kuantitas beli harus lebih dari nol',
          );
        }
        if (item.totalCost < 0) {
          throw const ValidationException(
            'Total biaya beli tidak boleh negatif',
          );
        }
        totalAmount += item.totalCost;
      }

      await txn.insert(DatabaseTables.purchases, <String, Object?>{
        'id': purchaseId,
        'purchase_number': purchaseNumber,
        'supplier_id': cleanSupplierId,
        'purchase_date': purchaseDateIso,
        'total_amount': totalAmount,
        'notes': cleanNotes,
        'created_at': isoNow,
        'updated_at': isoNow,
      });

      final affectedIngredients = <String>{};

      for (final item in items) {
        final ingRows = await txn.query(
          DatabaseTables.ingredients,
          where: 'id = ?',
          whereArgs: <Object?>[item.ingredientId],
          limit: 1,
        );
        if (ingRows.isEmpty) {
          throw const ValidationException('Bahan baku tidak ditemukan');
        }
        final ing = IngredientEntity.fromMap(ingRows.first);

        final expectedBaseUnit = UnitConstants.baseUnitFor(item.inputUnit);
        if (expectedBaseUnit != ing.baseUnit) {
          throw ValidationException(
            'Satuan "${item.inputUnit}" tidak sesuai dengan satuan dasar "${ing.baseUnit}" untuk ${ing.name}.',
          );
        }

        final baseQtyMilli = FixedPointMath.convertToBaseMilli(
          inputQuantityMilli: item.inputQuantityMilli,
          inputUnit: item.inputUnit,
        );
        final unitCostBaseMilli = FixedPointMath.calculateUnitCostMilli(
          totalCostRp: item.totalCost,
          baseQuantityMilli: baseQtyMilli,
        );
        final newAvgCostMilli =
            FixedPointMath.calculateWeightedAverageCostMilli(
              currentStockMilli: ing.stockQtyMilli,
              currentAvgCostMilli: ing.avgUnitCostMilli,
              addedBaseQuantityMilli: baseQtyMilli,
              totalPurchaseCostRp: item.totalCost,
            );
        final newStockMilli = ing.stockQtyMilli + baseQtyMilli;

        await txn.insert(DatabaseTables.purchaseItems, <String, Object?>{
          'id': IdGenerator.newUuid(),
          'purchase_id': purchaseId,
          'ingredient_id': ing.id,
          'input_quantity_milli': item.inputQuantityMilli,
          'input_unit': item.inputUnit,
          'base_quantity_milli': baseQtyMilli,
          'unit_cost_base_milli': unitCostBaseMilli,
          'total_cost': item.totalCost,
          'created_at': isoNow,
        });

        await txn.update(
          DatabaseTables.ingredients,
          <String, Object?>{
            'stock_qty_milli': newStockMilli,
            'last_unit_cost_milli': unitCostBaseMilli,
            'avg_unit_cost_milli': newAvgCostMilli,
            'last_purchased_at': purchaseDateIso,
            'updated_at': isoNow,
          },
          where: 'id = ?',
          whereArgs: <Object?>[ing.id],
        );

        await txn.insert(DatabaseTables.stockMovements, <String, Object?>{
          'id': IdGenerator.newUuid(),
          'item_type': 'INGREDIENT',
          'product_id': null,
          'ingredient_id': ing.id,
          'movement_type': 'PURCHASE',
          'quantity_delta_milli': baseQtyMilli,
          'balance_after_milli': newStockMilli,
          'unit_cost_milli': unitCostBaseMilli,
          'reference_type': 'PURCHASE',
          'reference_id': purchaseId,
          'notes': 'Pembelian $purchaseNumber',
          'created_at': isoNow,
        });

        affectedIngredients.add(ing.id);
      }

      if (totalAmount > 0) {
        await txn.insert(DatabaseTables.cashMovements, <String, Object?>{
          'id': IdGenerator.newUuid(),
          'movement_date': purchaseDateIso,
          'direction': 'OUT',
          'source_type': 'PURCHASE',
          'source_id': purchaseId,
          'amount': totalAmount,
          'description': 'Pembelian bahan baku $purchaseNumber',
          'is_simulation': 0,
          'created_at': isoNow,
        });
      }

      await _recalculateRecipeProductsHpp(txn, affectedIngredients);

      await _auditLogService.log(
        action: 'PURCHASE_RECORDED',
        entityType: 'PURCHASE',
        entityId: purchaseId,
        summary: 'Pembelian bahan baku $purchaseNumber sebesar Rp$totalAmount',
        executor: txn,
      );
    });

    return PurchaseEntity(
      id: purchaseId,
      purchaseNumber: purchaseNumber,
      supplierId: cleanSupplierId,
      purchaseDate: purchaseDateIso,
      totalAmount: totalAmount,
      notes: cleanNotes,
      createdAt: isoNow,
    );
  }

  Future<List<PurchaseEntity>> getPurchases({
    String? dateFrom,
    String? dateTo,
    int limit = 50,
  }) async {
    final db = await _appDatabase.database;
    final conditions = <String>[];
    final args = <Object?>[];
    if (dateFrom != null && dateFrom.isNotEmpty) {
      conditions.add('p.purchase_date >= ?');
      args.add(dateFrom);
    }
    if (dateTo != null && dateTo.isNotEmpty) {
      conditions.add('p.purchase_date <= ?');
      args.add(dateTo);
    }

    final whereClause = conditions.isEmpty
        ? ''
        : 'WHERE ${conditions.join(' AND ')}';
    final rows = await db.rawQuery(
      '''
      SELECT p.*, s.name AS supplier_name
      FROM ${DatabaseTables.purchases} p
      LEFT JOIN ${DatabaseTables.suppliers} s ON s.id = p.supplier_id
      $whereClause
      ORDER BY p.purchase_date DESC, p.created_at DESC
      LIMIT ?
    ''',
      <Object?>[...args, limit],
    );
    return rows.map(PurchaseEntity.fromMap).toList();
  }

  // --- STOCK ADJUSTMENTS & MOVEMENTS ---

  Future<void> adjustIngredientStock({
    required String ingredientId,
    required int inputQuantityMilli,
    required String inputUnit,
    required bool isAddition,
    String? notes,
  }) async {
    if (inputQuantityMilli <= 0) {
      throw const ValidationException(
        'Kuantitas penyesuaian harus lebih dari nol',
      );
    }

    final isoNow = DateFormatter.nowIsoUtc();

    await _appDatabase.runInTransaction((txn) async {
      final rows = await txn.query(
        DatabaseTables.ingredients,
        where: 'id = ?',
        whereArgs: <Object?>[ingredientId],
        limit: 1,
      );
      if (rows.isEmpty) {
        throw const ValidationException('Bahan baku tidak ditemukan');
      }
      final ing = IngredientEntity.fromMap(rows.first);
      if (UnitConstants.baseUnitFor(inputUnit) != ing.baseUnit) {
        throw ValidationException(
          'Satuan "$inputUnit" tidak cocok dengan satuan dasar "${ing.baseUnit}".',
        );
      }

      final baseQtyMilli = FixedPointMath.convertToBaseMilli(
        inputQuantityMilli: inputQuantityMilli,
        inputUnit: inputUnit,
      );
      final delta = isAddition ? baseQtyMilli : -baseQtyMilli;
      final newBalance = ing.stockQtyMilli + delta;
      if (newBalance < 0) {
        throw InsufficientStockException(
          'Stok "${ing.name}" tidak mencukupi untuk dikurangi.',
        );
      }

      await txn.update(
        DatabaseTables.ingredients,
        <String, Object?>{'stock_qty_milli': newBalance, 'updated_at': isoNow},
        where: 'id = ?',
        whereArgs: <Object?>[ingredientId],
      );

      await txn.insert(DatabaseTables.stockMovements, <String, Object?>{
        'id': IdGenerator.newUuid(),
        'item_type': 'INGREDIENT',
        'product_id': null,
        'ingredient_id': ingredientId,
        'movement_type': isAddition ? 'ADJUSTMENT_IN' : 'ADJUSTMENT_OUT',
        'quantity_delta_milli': delta,
        'balance_after_milli': newBalance,
        'unit_cost_milli': ing.avgUnitCostMilli,
        'reference_type': 'MANUAL',
        'reference_id': ingredientId,
        'notes':
            _nullIfBlank(notes) ??
            (isAddition ? 'Penambahan stok manual' : 'Pengurangan stok manual'),
        'created_at': isoNow,
      });

      await _auditLogService.log(
        action: 'STOCK_ADJUSTED',
        entityType: 'INGREDIENT',
        entityId: ingredientId,
        summary:
            'Penyesuaian stok "${ing.name}" (${isAddition ? '+' : '-'}$baseQtyMilli ${ing.baseUnit})',
        executor: txn,
      );
    });
  }

  Future<List<StockMovementEntity>> getStockMovements({
    String? itemType,
    String? ingredientId,
    String? productId,
    int limit = 100,
  }) async {
    final db = await _appDatabase.database;
    final conditions = <String>[];
    final args = <Object?>[];

    if (itemType != null && itemType.isNotEmpty) {
      conditions.add('sm.item_type = ?');
      args.add(itemType);
    }
    if (ingredientId != null && ingredientId.isNotEmpty) {
      conditions.add('sm.ingredient_id = ?');
      args.add(ingredientId);
    }
    if (productId != null && productId.isNotEmpty) {
      conditions.add('sm.product_id = ?');
      args.add(productId);
    }

    final whereClause = conditions.isEmpty
        ? ''
        : 'WHERE ${conditions.join(' AND ')}';

    final rows = await db.rawQuery(
      '''
      SELECT
        sm.*,
        COALESCE(i.name, p.name) AS item_name,
        COALESCE(i.base_unit, p.unit) AS item_unit
      FROM ${DatabaseTables.stockMovements} sm
      LEFT JOIN ${DatabaseTables.ingredients} i ON i.id = sm.ingredient_id
      LEFT JOIN ${DatabaseTables.products} p ON p.id = sm.product_id
      $whereClause
      ORDER BY sm.created_at DESC
      LIMIT ?
    ''',
      <Object?>[...args, limit],
    );
    return rows.map(StockMovementEntity.fromMap).toList();
  }

  Future<int> getLowStockCount() async {
    final db = await _appDatabase.database;
    final ingRes = await db.rawQuery('''
      SELECT COUNT(*) AS cnt FROM ${DatabaseTables.ingredients}
      WHERE is_active = 1
        AND (stock_qty_milli <= 0 OR (min_stock_milli > 0 AND stock_qty_milli <= min_stock_milli))
    ''');
    final prodRes = await db.rawQuery('''
      SELECT COUNT(*) AS cnt FROM ${DatabaseTables.products}
      WHERE is_active = 1
        AND stock_mode = '${AppConstants.stockModeDirect}'
        AND (stock_qty_milli <= 0 OR (min_stock_milli > 0 AND stock_qty_milli <= min_stock_milli))
    ''');
    final ingCnt = (ingRes.first['cnt'] as int?) ?? 0;
    final prodCnt = (prodRes.first['cnt'] as int?) ?? 0;
    return ingCnt + prodCnt;
  }

  // --- PRODUCT RECIPES & AUTO HPP ---

  Future<List<ProductRecipeItemEntity>> getProductRecipe(
    String productId,
  ) async {
    final db = await _appDatabase.database;
    final rows = await db.rawQuery(
      '''
      SELECT
        pr.*,
        i.name AS ingredient_name,
        i.base_unit AS ingredient_base_unit,
        i.avg_unit_cost_milli AS ingredient_avg_cost_milli
      FROM ${DatabaseTables.productRecipes} pr
      INNER JOIN ${DatabaseTables.ingredients} i ON i.id = pr.ingredient_id
      WHERE pr.product_id = ?
      ORDER BY LOWER(i.name) ASC
    ''',
      <Object?>[productId],
    );
    return rows.map(ProductRecipeItemEntity.fromMap).toList();
  }

  static int calculateRecipeTotalHpp(List<ProductRecipeItemEntity> items) {
    return items.fold(0, (sum, item) => sum + item.lineCostRp);
  }

  Future<int> saveProductRecipe({
    required String productId,
    required List<RecipeLineInput> lines,
    bool setHppMethodToRecipe = true,
  }) async {
    final seenIngredients = <String>{};
    for (final line in lines) {
      if (line.inputQuantityMilli <= 0) {
        throw const ValidationException(
          'Takaran bahan resep harus lebih dari nol',
        );
      }
      if (!seenIngredients.add(line.ingredientId)) {
        throw const ValidationException(
          'Bahan baku yang sama tidak boleh ditambahkan dua kali dalam satu resep.',
        );
      }
    }

    var totalHpp = 0;
    final isoNow = DateFormatter.nowIsoUtc();

    await _appDatabase.runInTransaction((txn) async {
      final prodRows = await txn.query(
        DatabaseTables.products,
        columns: const <String>['id', 'name', 'hpp_method'],
        where: 'id = ?',
        whereArgs: <Object?>[productId],
        limit: 1,
      );
      if (prodRows.isEmpty) {
        throw const ValidationException('Produk tidak ditemukan');
      }
      final productName = prodRows.first['name'] as String;

      await txn.delete(
        DatabaseTables.productRecipes,
        where: 'product_id = ?',
        whereArgs: <Object?>[productId],
      );

      for (final line in lines) {
        final ingRows = await txn.query(
          DatabaseTables.ingredients,
          where: 'id = ?',
          whereArgs: <Object?>[line.ingredientId],
          limit: 1,
        );
        if (ingRows.isEmpty) {
          throw const ValidationException('Bahan baku resep tidak ditemukan');
        }
        final ing = IngredientEntity.fromMap(ingRows.first);
        if (UnitConstants.baseUnitFor(line.inputUnit) != ing.baseUnit) {
          throw ValidationException(
            'Satuan "${line.inputUnit}" tidak sesuai dengan satuan dasar "${ing.baseUnit}" pada ${ing.name}.',
          );
        }

        final baseQtyMilli = FixedPointMath.convertToBaseMilli(
          inputQuantityMilli: line.inputQuantityMilli,
          inputUnit: line.inputUnit,
        );
        final lineCost = FixedPointMath.calculateLineCostRp(
          quantityBaseMilli: baseQtyMilli,
          unitCostMilli: ing.avgUnitCostMilli,
        );
        totalHpp += lineCost;

        await txn.insert(DatabaseTables.productRecipes, <String, Object?>{
          'id': IdGenerator.newUuid(),
          'product_id': productId,
          'ingredient_id': ing.id,
          'quantity_base_milli': baseQtyMilli,
          'input_unit': line.inputUnit,
          'input_quantity_milli': line.inputQuantityMilli,
          'created_at': isoNow,
          'updated_at': isoNow,
        });
      }

      final productUpdates = <String, Object?>{
        'updated_at': isoNow,
        if (setHppMethodToRecipe) 'hpp_method': AppConstants.hppMethodRecipe,
      };
      if (setHppMethodToRecipe ||
          prodRows.first['hpp_method'] == AppConstants.hppMethodRecipe) {
        productUpdates['hpp_amount'] = totalHpp;
      }

      await txn.update(
        DatabaseTables.products,
        productUpdates,
        where: 'id = ?',
        whereArgs: <Object?>[productId],
      );

      await _auditLogService.log(
        action: 'PRODUCT_RECIPE_UPDATED',
        entityType: 'PRODUCT',
        entityId: productId,
        summary: 'Resep produk "$productName" diperbarui (HPP Rp$totalHpp)',
        executor: txn,
      );
    });

    return totalHpp;
  }

  Future<void> _recalculateRecipeProductsHpp(
    Transaction txn,
    Set<String> affectedIngredientIds,
  ) async {
    if (affectedIngredientIds.isEmpty) return;

    final placeholders = List<String>.filled(
      affectedIngredientIds.length,
      '?',
    ).join(', ');
    final productRows = await txn.rawQuery('''
      SELECT DISTINCT p.id
      FROM ${DatabaseTables.products} p
      INNER JOIN ${DatabaseTables.productRecipes} pr ON pr.product_id = p.id
      WHERE p.hpp_method = '${AppConstants.hppMethodRecipe}'
        AND pr.ingredient_id IN ($placeholders)
    ''', affectedIngredientIds.toList());

    final isoNow = DateFormatter.nowIsoUtc();
    for (final row in productRows) {
      final productId = row['id'] as String;
      final recipeRows = await txn.rawQuery(
        '''
        SELECT
          pr.quantity_base_milli,
          i.avg_unit_cost_milli
        FROM ${DatabaseTables.productRecipes} pr
        INNER JOIN ${DatabaseTables.ingredients} i ON i.id = pr.ingredient_id
        WHERE pr.product_id = ?
      ''',
        <Object?>[productId],
      );

      var newHpp = 0;
      for (final r in recipeRows) {
        newHpp += FixedPointMath.calculateLineCostRp(
          quantityBaseMilli: (r['quantity_base_milli'] as int?) ?? 0,
          unitCostMilli: (r['avg_unit_cost_milli'] as int?) ?? 0,
        );
      }

      // Hanya memperbarui master produk; snapshot histori transaksi tidak berubah.
      await txn.update(
        DatabaseTables.products,
        <String, Object?>{'hpp_amount': newHpp, 'updated_at': isoNow},
        where: 'id = ?',
        whereArgs: <Object?>[productId],
      );
    }
  }

  static String? _nullIfBlank(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    return value.trim();
  }
}
