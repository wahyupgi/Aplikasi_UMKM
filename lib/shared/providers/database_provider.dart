import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/database/app_database.dart';
import '../../core/database/database_schema.dart';
import '../../core/services/audit_log_service.dart';

/// Provider instance tunggal [AppDatabase]. Dapat di-override pada test.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final appDb = AppDatabase();
  ref.onDispose(appDb.close);
  return appDb;
});

/// Membuka koneksi SQLite secara asinkron.
final databaseProvider = FutureProvider<Database>((ref) async {
  final appDb = ref.watch(appDatabaseProvider);
  return appDb.database;
});

/// Provider layanan audit log lokal.
final auditLogServiceProvider = Provider<AuditLogService>((ref) {
  return AuditLogService(ref.watch(appDatabaseProvider));
});

/// Ringkasan status kesehatan database lokal untuk verifikasi di halaman Profil.
class DatabaseHealthStatus {
  const DatabaseHealthStatus({
    required this.isHealthy,
    required this.tableCount,
    required this.schemaVersion,
    required this.databasePath,
  });

  final bool isHealthy;
  final int tableCount;
  final int schemaVersion;
  final String databasePath;
}

final databaseHealthProvider = FutureProvider<DatabaseHealthStatus>((
  ref,
) async {
  final appDb = ref.watch(appDatabaseProvider);
  final db = await appDb.database;
  final isHealthy = await appDb.checkIntegrity();
  final version = await db.getVersion();
  final path = await appDb.resolveDatabasePath();
  final tableRows = await db.rawQuery(
    "SELECT COUNT(*) AS cnt FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%';",
  );
  final tableCount = (tableRows.first['cnt'] as int?) ?? 0;

  return DatabaseHealthStatus(
    isHealthy: isHealthy,
    tableCount: tableCount,
    schemaVersion: version,
    databasePath: path,
  );
});

/// Membaca nilai pengaturan aplikasi dari tabel `app_settings`.
final appSettingProvider = FutureProvider.family<String?, String>((
  ref,
  key,
) async {
  final appDb = ref.watch(appDatabaseProvider);
  final db = await appDb.database;
  final rows = await db.query(
    DatabaseTables.appSettings,
    columns: const <String>['value'],
    where: 'key = ?',
    whereArgs: <Object?>[key],
    limit: 1,
  );
  if (rows.isEmpty) return null;
  return rows.first['value'] as String?;
});
