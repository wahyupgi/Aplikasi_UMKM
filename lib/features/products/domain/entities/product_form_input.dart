import '../../../../core/constants/app_constants.dart';

/// Input pembuatan atau pembaruan master produk.
class ProductFormInput {
  const ProductFormInput({
    required this.name,
    this.categoryId,
    this.sku,
    this.imagePath,
    required this.sellingPrice,
    this.hppAmount = 0,
    this.hppMethod = AppConstants.hppMethodManual,
    this.unit = 'porsi',
    this.description,
    this.stockMode = AppConstants.stockModeNone,
    this.stockQtyMilli = 0,
    this.minStockMilli = 0,
    this.isActive = true,
    this.isAvailable = true,
  });

  final String name;
  final String? categoryId;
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
}
