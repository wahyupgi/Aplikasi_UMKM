import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart' as sqflite;

import '../constants/app_constants.dart';
import '../exceptions/app_exception.dart' as app_ex;
import 'database_migrations.dart';
import 'database_schema.dart';

/// Pengelola koneksi SQLite lokal UsahaFlow.
/// Mendukung injeksi `databaseFactory` & `customPath` untuk unit/widget testing.
class AppDatabase {
  AppDatabase({
    sqflite.DatabaseFactory? databaseFactory,
    this.customPath,
    this.version = AppConstants.databaseVersion,
  }) : _databaseFactory = databaseFactory ?? sqflite.databaseFactory;

  final sqflite.DatabaseFactory _databaseFactory;
  final String? customPath;
  final int version;

  sqflite.Database? _database;

  sqflite.DatabaseFactory get databaseFactory => _databaseFactory;
  bool get isInMemory => _isInMemory;
  bool get _isInMemory => customPath == sqflite.inMemoryDatabasePath;

  Future<sqflite.Database> get database async {
    if (_database != null && _database!.isOpen) {
      return _database!;
    }
    _database = await _open();
    return _database!;
  }

  Future<String> resolveDatabasePath() async {
    if (customPath != null) {
      return customPath!;
    }
    final databasesPath = await _databaseFactory.getDatabasesPath();
    return p.join(databasesPath, AppConstants.databaseName);
  }

  Future<sqflite.Database> _open() async {
    try {
      final path = await resolveDatabasePath();
      return await _databaseFactory.openDatabase(
        path,
        options: sqflite.OpenDatabaseOptions(
          version: version,
          singleInstance: !_isInMemory,
          onConfigure: _onConfigure,
          onCreate: DatabaseMigrations.onCreate,
          onUpgrade: (db, oldVersion, newVersion) =>
              DatabaseMigrations.onUpgrade(db, oldVersion, newVersion),
        ),
      );
    } on sqflite.DatabaseException catch (e) {
      throw app_ex.DatabaseException(
        'Gagal membuka database lokal: $e',
        cause: e,
      );
    }
  }

  Future<void> _onConfigure(sqflite.Database db) async {
    await db.execute('PRAGMA foreign_keys = ON;');
    if (!_isInMemory) {
      // Gunakan rawQuery agar kompatibel dengan SQLite Android ketika mengaktifkan WAL.
      await db.rawQuery('PRAGMA journal_mode = WAL;');
      await db.rawQuery('PRAGMA busy_timeout = 5000;');
    }
  }

  /// Menjalankan operasi di dalam transaksi SQLite atomik (rollback otomatis saat gagal).
  Future<T> runInTransaction<T>(
    Future<T> Function(sqflite.Transaction txn) action,
  ) async {
    final db = await database;
    return db.transaction(action);
  }

  /// Mengonsolidasikan file WAL ke database utama sebelum proses backup.
  Future<void> checkpointWal() async {
    if (_isInMemory) return;
    final db = await database;
    await db.rawQuery('PRAGMA wal_checkpoint(TRUNCATE);');
  }

  /// Memeriksa integritas struktur SQLite dan kelengkapan 21 tabel inti.
  Future<bool> checkIntegrity() async {
    final db = await database;
    final integrityRows = await db.rawQuery('PRAGMA integrity_check;');
    final isOk =
        integrityRows.isNotEmpty &&
        integrityRows.first.values.first?.toString().toLowerCase() == 'ok';
    if (!isOk) return false;

    final tableRows = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%';",
    );
    final existingTables = tableRows
        .map((row) => row['name'] as String?)
        .whereType<String>()
        .toSet();

    for (final requiredTable in DatabaseTables.allTables) {
      if (!existingTables.contains(requiredTable)) {
        return false;
      }
    }
    return true;
  }

  Future<String?> getSetting(String key) async {
    final db = await database;
    final rows = await db.query(
      DatabaseTables.appSettings,
      columns: const <String>['value'],
      where: 'key = ?',
      whereArgs: <Object?>[key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> setSetting(
    String key,
    String value, {
    required String updatedAtIso,
  }) async {
    final db = await database;
    await db.insert(DatabaseTables.appSettings, <String, Object?>{
      'key': key,
      'value': value,
      'updated_at': updatedAtIso,
    }, conflictAlgorithm: sqflite.ConflictAlgorithm.replace);
  }

  Future<void> close() async {
    if (_database != null && _database!.isOpen) {
      await _database!.close();
    }
    _database = null;
  }
}
