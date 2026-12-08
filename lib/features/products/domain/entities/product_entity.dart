import '../../../../core/constants/app_constants.dart';

/// Entitas master produk pada tabel `products`.
class ProductEntity {
  const ProductEntity({
    required this.id,
    this.categoryId,
    this.categoryName,
    required this.name,
    this.sku,
    this.imagePath,
    required this.sellingPrice,
    required this.hppAmount,
    required this.hppMethod,
    required this.unit,
    this.description,
    required this.stockMode,
    required this.stockQtyMilli,
    required this.minStockMilli,
    required this.isActive,
    required this.isAvailable,
    required this.isDemo,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String? categoryId;
  final String? categoryName;
  final String name;
  final String? sku;
  final String? imagePath;
  final int sellingPrice;
  final int hppAmount;
  final String hppMethod;
  final String unit;
  final String? description;
  final String stockMode;
  final int stockQtyMilli;
  final int minStockMilli;
  final bool isActive;
  final bool isAvailable;
  final bool isDemo;
  final String createdAt;
  final String updatedAt;

  int get grossProfitPerUnit => sellingPrice - hppAmount;
  bool get isDirectStock => stockMode == AppConstants.stockModeDirect;
  bool get isLowDirectStock =>
      isDirectStock && minStockMilli > 0 && stockQtyMilli <= minStockMilli;

  factory ProductEntity.fromMap(Map<String, Object?> map) {
    return ProductEntity(
      id: map['id'] as String,
      categoryId: map['category_id'] as String?,
      categoryName: map['category_name'] as String?,
      name: map['name'] as String,
      sku: map['sku'] as String?,
      imagePath: map['image_path'] as String?,
      sellingPrice: (map['selling_price'] as int?) ?? 0,
      hppAmount: (map['hpp_amount'] as int?) ?? 0,
      hppMethod: (map['hpp_method'] as String?) ?? AppConstants.hppMethodManual,
      unit: (map['unit'] as String?) ?? 'porsi',
      description: map['description'] as String?,
      stockMode: (map['stock_mode'] as String?) ?? AppConstants.stockModeNone,
      stockQtyMilli: (map['stock_qty_milli'] as int?) ?? 0,
      minStockMilli: (map['min_stock_milli'] as int?) ?? 0,
      isActive: ((map['is_active'] as int?) ?? 1) == 1,
      isAvailable: ((map['is_available'] as int?) ?? 1) == 1,
      isDemo: ((map['is_demo'] as int?) ?? 0) == 1,
      createdAt: map['created_at'] as String,
      updatedAt: map['updated_at'] as String,
    );
  }
}
