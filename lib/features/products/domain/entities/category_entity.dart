/// Entitas kategori produk pada tabel `categories`.
class CategoryEntity {
  const CategoryEntity({
    required this.id,
    required this.name,
    required this.sortOrder,
    required this.isActive,
    required this.isDemo,
    required this.createdAt,
    required this.updatedAt,
    this.productCount = 0,
  });

  final String id;
  final String name;
  final int sortOrder;
  final bool isActive;
  final bool isDemo;
  final String createdAt;
  final String updatedAt;
  final int productCount;

  factory CategoryEntity.fromMap(Map<String, Object?> map) {
    return CategoryEntity(
      id: map['id'] as String,
      name: map['name'] as String,
      sortOrder: (map['sort_order'] as int?) ?? 0,
      isActive: ((map['is_active'] as int?) ?? 1) == 1,
      isDemo: ((map['is_demo'] as int?) ?? 0) == 1,
      createdAt: map['created_at'] as String,
      updatedAt: map['updated_at'] as String,
      productCount: (map['product_count'] as int?) ?? 0,
    );
  }
}
