import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_schema.dart';
import '../../../../core/exceptions/app_exception.dart';
import '../../../../core/services/audit_log_service.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/utils/id_generator.dart';
import '../../domain/entities/category_entity.dart';

/// Repository CRUD kategori produk pada SQLite.
class CategoryRepository {
  CategoryRepository({
    required this._appDatabase,
    required this._auditLogService,
  });

  final AppDatabase _appDatabase;
  final AuditLogService _auditLogService;

  Future<List<CategoryEntity>> getCategories({
    bool includeInactive = false,
  }) async {
    final db = await _appDatabase.database;
    final whereClause = includeInactive ? '' : 'WHERE c.is_active = 1';
    final rows = await db.rawQuery('''
      SELECT
        c.*,
        COUNT(p.id) AS product_count
      FROM ${DatabaseTables.categories} c
      LEFT JOIN ${DatabaseTables.products} p ON p.category_id = c.id
      $whereClause
      GROUP BY c.id
      ORDER BY c.sort_order ASC, LOWER(c.name) ASC
    ''');
    return rows.map(CategoryEntity.fromMap).toList();
  }

  Future<CategoryEntity> createCategory({required String name}) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const ValidationException('Nama kategori wajib diisi');
    }

    final db = await _appDatabase.database;
    final existing = await db.query(
      DatabaseTables.categories,
      where: 'LOWER(name) = LOWER(?)',
      whereArgs: <Object?>[trimmed],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      throw ValidationException('Kategori "$trimmed" sudah ada');
    }

    final countRows = await db.rawQuery(
      'SELECT COALESCE(MAX(sort_order), 0) AS max_order FROM ${DatabaseTables.categories}',
    );
    final nextOrder = ((countRows.first['max_order'] as int?) ?? 0) + 1;
    final now = DateFormatter.nowIsoUtc();
    final id = IdGenerator.newUuid();

    await db.insert(DatabaseTables.categories, <String, Object?>{
      'id': id,
      'name': trimmed,
      'sort_order': nextOrder,
      'is_active': 1,
      'is_demo': 0,
      'created_at': now,
      'updated_at': now,
    });

    await _auditLogService.log(
      action: 'CATEGORY_CREATED',
      entityType: 'CATEGORY',
      entityId: id,
      summary: 'Kategori "$trimmed" ditambahkan',
    );

    return CategoryEntity(
      id: id,
      name: trimmed,
      sortOrder: nextOrder,
      isActive: true,
      isDemo: false,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<void> updateCategory({
    required String id,
    required String name,
    bool? isActive,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const ValidationException('Nama kategori wajib diisi');
    }

    final db = await _appDatabase.database;
    final duplicate = await db.query(
      DatabaseTables.categories,
      where: 'LOWER(name) = LOWER(?) AND id != ?',
      whereArgs: <Object?>[trimmed, id],
      limit: 1,
    );
    if (duplicate.isNotEmpty) {
      throw ValidationException('Kategori "$trimmed" sudah ada');
    }

    final now = DateFormatter.nowIsoUtc();
    final values = <String, Object?>{
      'name': trimmed,
      'updated_at': now,
      if (isActive != null) 'is_active': isActive ? 1 : 0,
    };

    final affected = await db.update(
      DatabaseTables.categories,
      values,
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
    if (affected == 0) {
      throw const ValidationException('Kategori tidak ditemukan');
    }

    await _auditLogService.log(
      action: 'CATEGORY_UPDATED',
      entityType: 'CATEGORY',
      entityId: id,
      summary: 'Kategori "$trimmed" diperbarui',
    );
  }

  Future<void> deleteCategory(String id) async {
    final db = await _appDatabase.database;
    final productRef = await db.query(
      DatabaseTables.products,
      columns: const <String>['id'],
      where: 'category_id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    if (productRef.isNotEmpty) {
      throw const ValidationException(
        'Kategori masih digunakan oleh produk. Pindahkan atau nonaktifkan produk terlebih dahulu.',
      );
    }

    final deleted = await db.delete(
      DatabaseTables.categories,
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
    if (deleted == 0) {
      throw const ValidationException('Kategori tidak ditemukan');
    }

    await _auditLogService.log(
      action: 'CATEGORY_DELETED',
      entityType: 'CATEGORY',
      entityId: id,
      summary: 'Kategori dihapus',
    );
  }
}
