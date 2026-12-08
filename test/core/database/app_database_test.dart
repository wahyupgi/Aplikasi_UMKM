import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:usahaflow/core/constants/app_constants.dart';
import 'package:usahaflow/core/database/app_database.dart';
import 'package:usahaflow/core/database/database_migrations.dart';
import 'package:usahaflow/core/database/database_schema.dart';
import 'package:usahaflow/core/database/database_seeder.dart';
import 'package:usahaflow/core/services/audit_log_service.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  late AppDatabase appDb;

  setUp(() {
    appDb = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
  });

  tearDown(() async {
    await appDb.close();
  });

  test('membuat seluruh 21 tabel inti dan mengaktifkan foreign_keys', () async {
    final db = await appDb.database;

    final fkResult = await db.rawQuery('PRAGMA foreign_keys;');
    expect(fkResult.first.values.first, 1);

    final tablesResult = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%';",
    );
    final actualTables = tablesResult
        .map((row) => row['name'] as String)
        .toSet();

    for (final expectedTable in DatabaseTables.allTables) {
      expect(
        actualTables.contains(expectedTable),
        isTrue,
        reason: 'Tabel $expectedTable harus dibuat oleh onCreate',
      );
    }
    expect(actualTables.length, DatabaseTables.allTables.length);
    expect(await appDb.checkIntegrity(), isTrue);
  });

  test('seedDefaults mengisi app_settings & 9 kategori pengeluaran tanpa produk demo', () async {
    final db = await appDb.database;

    final expCats = await db.query(DatabaseTables.expenseCategories);
    expect(expCats.length, 9);

    final taxSetting = await appDb.getSetting(SettingKeys.taxRateBps);
    expect(taxSetting, '1000');

    final demoFlag = await appDb.getSetting(SettingKeys.demoDataLoaded);
    expect(demoFlag, 'false');

    final products = await db.query(DatabaseTables.products);
    expect(products, isEmpty);
  });

  test('seedDemoData mengisi tepat 6 produk contoh sesuai harga & HPP secara idempoten', () async {
    final db = await appDb.database;
    await DatabaseSeeder.seedDemoData(db);
    await DatabaseSeeder.seedDemoData(db); // panggil dua kali (idempoten)

    final products = await db.query(
      DatabaseTables.products,
      orderBy: 'selling_price DESC',
    );
    expect(products.length, 6);

    final byName = <String, Map<String, Object?>>{
      for (final row in products) row['name'] as String: row,
    };
    expect(byName['Bakso Jumbo']?['selling_price'], 20000);
    expect(byName['Bakso Jumbo']?['hpp_amount'], 10000);
    expect(byName['Bakso Biasa']?['selling_price'], 15000);
    expect(byName['Bakso Biasa']?['hpp_amount'], 7500);
    expect(byName['Mie Ayam']?['selling_price'], 12000);
    expect(byName['Mie Ayam']?['hpp_amount'], 6000);
    expect(byName['Es Teh']?['selling_price'], 5000);
    expect(byName['Es Teh']?['hpp_amount'], 2000);
    expect(byName['Es Jeruk']?['selling_price'], 7000);
    expect(byName['Es Jeruk']?['hpp_amount'], 3000);
    expect(byName['Air Mineral']?['selling_price'], 4000);
    expect(byName['Air Mineral']?['hpp_amount'], 2000);
    expect(await appDb.getSetting(SettingKeys.demoDataLoaded), 'true');
  });

  test(
    'menegakkan foreign key, CHECK constraint, dan UNIQUE constraint',
    () async {
      final db = await appDb.database;
      const now = '2026-12-08T02:30:00.000Z';

      // Foreign key gagal: category_id tidak ada
      await expectLater(
        () => db.insert(DatabaseTables.products, <String, Object?>{
          'id': 'p-invalid-fk',
          'category_id': 'cat-tidak-ada',
          'name': 'Produk Tes',
          'selling_price': 10000,
          'hpp_amount': 5000,
          'created_at': now,
          'updated_at': now,
        }),
        throwsA(isA<DatabaseException>()),
      );

      // CHECK gagal: selling_price negatif
      await expectLater(
        () => db.insert(DatabaseTables.products, <String, Object?>{
          'id': 'p-neg-price',
          'name': 'Produk Negatif',
          'selling_price': -100,
          'hpp_amount': 0,
          'created_at': now,
          'updated_at': now,
        }),
        throwsA(isA<DatabaseException>()),
      );

      // UNIQUE gagal: transaction_number ganda
      await db.insert(DatabaseTables.transactions, <String, Object?>{
        'id': 'txn-1',
        'transaction_number': 'TRX-20261208-0001',
        'idempotency_key': 'idem-1',
        'business_date': '2026-12-08',
        'subtotal': 25000,
        'discount_amount': 0,
        'net_sales': 25000,
        'tax_enabled': 1,
        'tax_rate_bps': 1000,
        'tax_amount': 2500,
        'grand_total': 27500,
        'total_hpp': 12000,
        'gross_profit': 13000,
        'payment_method': 'CASH',
        'payment_status': 'PAID',
        'is_simulation': 0,
        'created_at': now,
        'updated_at': now,
      });

      await expectLater(
        () => db.insert(DatabaseTables.transactions, <String, Object?>{
          'id': 'txn-2',
          'transaction_number': 'TRX-20261208-0001',
          'idempotency_key': 'idem-2',
          'business_date': '2026-12-08',
          'subtotal': 10000,
          'discount_amount': 0,
          'net_sales': 10000,
          'tax_enabled': 0,
          'tax_rate_bps': 0,
          'tax_amount': 0,
          'grand_total': 10000,
          'total_hpp': 5000,
          'gross_profit': 5000,
          'payment_method': 'CASH',
          'payment_status': 'PAID',
          'is_simulation': 0,
          'created_at': now,
          'updated_at': now,
        }),
        throwsA(isA<DatabaseException>()),
      );
    },
  );

  test('transaksi atomik melakukan rollback penuh saat terjadi kegagalan di tengah proses', () async {
    final db = await appDb.database;
    const now = '2026-12-08T02:30:00.000Z';

    await expectLater(
      () => appDb.runInTransaction((txn) async {
        await txn.insert(DatabaseTables.categories, <String, Object?>{
          'id': 'cat-rollback',
          'name': 'Kategori Sementara',
          'created_at': now,
          'updated_at': now,
        });
        throw StateError('Simulasi kegagalan di tengah checkout');
      }),
      throwsStateError,
    );

    final rows = await db.query(
      DatabaseTables.categories,
      where: 'id = ?',
      whereArgs: const <Object?>['cat-rollback'],
    );
    expect(rows, isEmpty);
  });

  test('DatabaseMigrations.onUpgrade menjalankan migrasi berurutan tanpa menghapus data pengguna', () async {
    final db = await appDb.database;
    const now = '2026-12-08T02:30:00.000Z';

    await db.insert(DatabaseTables.categories, <String, Object?>{
      'id': 'cat-existing',
      'name': 'Bakso',
      'created_at': now,
      'updated_at': now,
    });

    final appliedVersions = <int>[];
    await DatabaseMigrations.onUpgrade(
      db,
      1,
      3,
      stepsOverride: <int, MigrationStep>{
        2: (txn) async {
          appliedVersions.add(2);
          await txn.execute(
            'ALTER TABLE ${DatabaseTables.categories} ADD COLUMN color_hex TEXT;',
          );
        },
        3: (txn) async {
          appliedVersions.add(3);
        },
      },
    );

    expect(appliedVersions, <int>[2, 3]);
    final preserved = await db.query(
      DatabaseTables.categories,
      where: 'id = ?',
      whereArgs: const <Object?>['cat-existing'],
    );
    expect(preserved.length, 1);
    expect(preserved.first['name'], 'Bakso');
  });

  test('AuditLogService mencatat aktivitas penting ke audit_logs', () async {
    final auditService = AuditLogService(appDb);
    await auditService.log(
      action: 'TEST_ACTION',
      entityType: 'SYSTEM',
      summary: 'Pengujian penulisan audit log',
      metadata: const <String, Object?>{'phase': 1},
    );

    final db = await appDb.database;
    final logs = await db.query(DatabaseTables.auditLogs);
    expect(logs.length, 1);
    expect(logs.first['action'], 'TEST_ACTION');
    expect(logs.first['summary'], 'Pengujian penulisan audit log');
  });
}
