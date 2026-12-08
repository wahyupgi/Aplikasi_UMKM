import '../../../../core/utils/fixed_point_math.dart';

/// Entitas pemasok bahan baku (`suppliers`).
class SupplierEntity {
  const SupplierEntity({
    required this.id,
    required this.name,
    this.phone,
    this.address,
    this.notes,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String? phone;
  final String? address;
  final String? notes;
  final bool isActive;
  final String createdAt;
  final String updatedAt;

  factory SupplierEntity.fromMap(Map<String, Object?> map) {
    return SupplierEntity(
      id: map['id'] as String,
      name: map['name'] as String,
      phone: map['phone'] as String?,
      address: map['address'] as String?,
      notes: map['notes'] as String?,
      isActive: ((map['is_active'] as int?) ?? 1) == 1,
      createdAt: map['created_at'] as String,
      updatedAt: map['updated_at'] as String,
    );
  }
}

/// Entitas bahan baku (`ingredients`) dengan satuan dasar & Weighted Average Cost.
class IngredientEntity {
  const IngredientEntity({
    required this.id,
    required this.name,
    required this.baseUnit,
    required this.stockQtyMilli,
    required this.minStockMilli,
    required this.lastUnitCostMilli,
    required this.avgUnitCostMilli,
    this.defaultSupplierId,
    this.supplierName,
    this.lastPurchasedAt,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String baseUnit;
  final int stockQtyMilli;
  final int minStockMilli;
  final int lastUnitCostMilli;
  final int avgUnitCostMilli;
  final String? defaultSupplierId;
  final String? supplierName;
  final String? lastPurchasedAt;
  final bool isActive;
  final String createdAt;
  final String updatedAt;

  bool get isOutOfStock => stockQtyMilli <= 0;
  bool get isLowStock =>
      isOutOfStock || (minStockMilli > 0 && stockQtyMilli <= minStockMilli);

  String get formattedStock {
    final value = FixedPointMath.fromMilli(stockQtyMilli);
    final formatted = value == value.roundToDouble()
        ? value.round().toString()
        : value.toStringAsFixed(2);
    return '$formatted $baseUnit';
  }

  int get avgCostPerBaseUnitRp =>
      (avgUnitCostMilli / FixedPointMath.scale).round();

  factory IngredientEntity.fromMap(Map<String, Object?> map) {
    return IngredientEntity(
      id: map['id'] as String,
      name: map['name'] as String,
      baseUnit: map['base_unit'] as String,
      stockQtyMilli: (map['stock_qty_milli'] as int?) ?? 0,
      minStockMilli: (map['min_stock_milli'] as int?) ?? 0,
      lastUnitCostMilli: (map['last_unit_cost_milli'] as int?) ?? 0,
      avgUnitCostMilli: (map['avg_unit_cost_milli'] as int?) ?? 0,
      defaultSupplierId: map['default_supplier_id'] as String?,
      supplierName: map['supplier_name'] as String?,
      lastPurchasedAt: map['last_purchased_at'] as String?,
      isActive: ((map['is_active'] as int?) ?? 1) == 1,
      createdAt: map['created_at'] as String,
      updatedAt: map['updated_at'] as String,
    );
  }
}

/// Baris komposisi bahan pada resep produk (`product_recipes`).
class ProductRecipeItemEntity {
  const ProductRecipeItemEntity({
    required this.id,
    required this.productId,
    required this.ingredientId,
    required this.ingredientName,
    required this.ingredientBaseUnit,
    required this.ingredientAvgCostMilli,
    required this.quantityBaseMilli,
    required this.inputUnit,
    required this.inputQuantityMilli,
  });

  final String id;
  final String productId;
  final String ingredientId;
  final String ingredientName;
  final String ingredientBaseUnit;
  final int ingredientAvgCostMilli;
  final int quantityBaseMilli;
  final String inputUnit;
  final int inputQuantityMilli;

  int get lineCostRp => FixedPointMath.calculateLineCostRp(
    quantityBaseMilli: quantityBaseMilli,
    unitCostMilli: ingredientAvgCostMilli,
  );

  String get formattedInputQty {
    final value = FixedPointMath.fromMilli(inputQuantityMilli);
    final formatted = value == value.roundToDouble()
        ? value.round().toString()
        : value.toStringAsFixed(2);
    return '$formatted $inputUnit';
  }

  factory ProductRecipeItemEntity.fromMap(Map<String, Object?> map) {
    return ProductRecipeItemEntity(
      id: map['id'] as String,
      productId: map['product_id'] as String,
      ingredientId: map['ingredient_id'] as String,
      ingredientName: map['ingredient_name'] as String,
      ingredientBaseUnit: map['ingredient_base_unit'] as String,
      ingredientAvgCostMilli: (map['ingredient_avg_cost_milli'] as int?) ?? 0,
      quantityBaseMilli: (map['quantity_base_milli'] as int?) ?? 0,
      inputUnit: map['input_unit'] as String,
      inputQuantityMilli: (map['input_quantity_milli'] as int?) ?? 0,
    );
  }
}

class PurchaseItemInput {
  const PurchaseItemInput({
    required this.ingredientId,
    required this.inputQuantityMilli,
    required this.inputUnit,
    required this.totalCost,
  });

  final String ingredientId;
  final int inputQuantityMilli;
  final String inputUnit;
  final int totalCost;
}

class PurchaseEntity {
  const PurchaseEntity({
    required this.id,
    required this.purchaseNumber,
    this.supplierId,
    this.supplierName,
    required this.purchaseDate,
    required this.totalAmount,
    this.notes,
    required this.createdAt,
  });

  final String id;
  final String purchaseNumber;
  final String? supplierId;
  final String? supplierName;
  final String purchaseDate;
  final int totalAmount;
  final String? notes;
  final String createdAt;

  factory PurchaseEntity.fromMap(Map<String, Object?> map) {
    return PurchaseEntity(
      id: map['id'] as String,
      purchaseNumber: map['purchase_number'] as String,
      supplierId: map['supplier_id'] as String?,
      supplierName: map['supplier_name'] as String?,
      purchaseDate: map['purchase_date'] as String,
      totalAmount: (map['total_amount'] as int?) ?? 0,
      notes: map['notes'] as String?,
      createdAt: map['created_at'] as String,
    );
  }
}

class StockMovementEntity {
  const StockMovementEntity({
    required this.id,
    required this.itemType,
    this.productId,
    this.ingredientId,
    required this.itemName,
    required this.unit,
    required this.movementType,
    required this.quantityDeltaMilli,
    required this.balanceAfterMilli,
    required this.unitCostMilli,
    this.referenceType,
    this.referenceId,
    this.notes,
    required this.createdAt,
  });

  final String id;
  final String itemType; // PRODUCT, INGREDIENT
  final String? productId;
  final String? ingredientId;
  final String itemName;
  final String unit;
  final String movementType;
  final int quantityDeltaMilli;
  final int balanceAfterMilli;
  final int unitCostMilli;
  final String? referenceType;
  final String? referenceId;
  final String? notes;
  final String createdAt;

  bool get isAddition => quantityDeltaMilli > 0;

  String get formattedDelta {
    final absVal = FixedPointMath.fromMilli(quantityDeltaMilli.abs());
    final numStr = absVal == absVal.roundToDouble()
        ? absVal.round().toString()
        : absVal.toStringAsFixed(2);
    return '${isAddition ? '+' : '-'}$numStr $unit';
  }

  String get formattedBalance {
    final val = FixedPointMath.fromMilli(balanceAfterMilli);
    final numStr = val == val.roundToDouble()
        ? val.round().toString()
        : val.toStringAsFixed(2);
    return '$numStr $unit';
  }

  factory StockMovementEntity.fromMap(Map<String, Object?> map) {
    return StockMovementEntity(
      id: map['id'] as String,
      itemType: map['item_type'] as String,
      productId: map['product_id'] as String?,
      ingredientId: map['ingredient_id'] as String?,
      itemName: (map['item_name'] as String?) ?? '-',
      unit: (map['item_unit'] as String?) ?? '',
      movementType: map['movement_type'] as String,
      quantityDeltaMilli: (map['quantity_delta_milli'] as int?) ?? 0,
      balanceAfterMilli: (map['balance_after_milli'] as int?) ?? 0,
      unitCostMilli: (map['unit_cost_milli'] as int?) ?? 0,
      referenceType: map['reference_type'] as String?,
      referenceId: map['reference_id'] as String?,
      notes: map['notes'] as String?,
      createdAt: map['created_at'] as String,
    );
  }
}

class RecipeLineInput {
  const RecipeLineInput({
    required this.ingredientId,
    required this.inputQuantityMilli,
    required this.inputUnit,
  });

  final String ingredientId;
  final int inputQuantityMilli;
  final String inputUnit;
}
