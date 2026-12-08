import 'package:sqflite/sqflite.dart';

import 'database_schema.dart';
import 'database_seeder.dart';

typedef MigrationStep = Future<void> Function(Transaction txn);

/// Mengelola pembuatan skema awal dan migrasi versi database secara non-destruktif.
abstract final class DatabaseMigrations {
  /// Peta migrasi terurut berdasarkan versi tujuan (`targetVersion -> step`).
  static final Map<int, MigrationStep> defaultSteps = <int, MigrationStep>{};

  static Future<void> onCreate(Database db, int version) async {
    await db.transaction((txn) async {
      for (final statement in DatabaseSchema.createTableStatements) {
        await txn.execute(statement);
      }
      for (final indexStatement in DatabaseSchema.createIndexStatements) {
        await txn.execute(indexStatement);
      }
      await DatabaseSeeder.seedDefaults(txn);
    });
  }

  /// Menjalankan migrasi berurutan dari [oldVersion] ke [newVersion] di dalam
  /// transaksi SQLite tanpa menghapus data pengguna.
  static Future<void> onUpgrade(
    Database db,
    int oldVersion,
    int newVersion, {
    Map<int, MigrationStep>? stepsOverride,
  }) async {
    final steps = stepsOverride ?? defaultSteps;
    if (oldVersion >= newVersion) return;

    await db.transaction((txn) async {
      for (
        var targetVersion = oldVersion + 1;
        targetVersion <= newVersion;
        targetVersion++
      ) {
        final step = steps[targetVersion];
        if (step != null) {
          await step(txn);
        }
      }
    });
  }
}
