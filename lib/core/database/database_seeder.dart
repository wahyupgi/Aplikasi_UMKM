import 'package:sqflite/sqflite.dart';

import '../constants/app_constants.dart';
import '../utils/date_formatter.dart';
import 'database_schema.dart';

/// Seeder data bawaan wajib (`app_settings` dan `expense_categories`) serta
/// data demo opsional (hanya dijalankan bila pengguna memilih mode simulasi/contoh).
abstract final class DatabaseSeeder {
  static const List<String> defaultExpenseCategories = <String>[
    'Gas',
    'Listrik',
    'Air',
    'Sewa tempat',
    'Transportasi',
    'Gaji',
    'Kemasan',
    'Perawatan',
    'Pengeluaran lainnya',
  ];

  /// Mengisi pengaturan default aplikasi dan 9 kategori pengeluaran bawaan
  /// secara idempoten tanpa menyentuh data transaksi atau produk demo.
  static Future<void> seedDefaults(DatabaseExecutor db) async {
    final now = DateFormatter.nowIsoUtc();

    final defaultSettings = <String, String>{
      SettingKeys.onboardingCompleted: 'false',
      SettingKeys.taxEnabled: 'true',
      SettingKeys.taxRateBps: '${AppConstants.defaultTaxRateBps}',
      SettingKeys.taxLabel: AppConstants.defaultTaxLabel,
      SettingKeys.themeMode: 'system',
      SettingKeys.pinEnabled: 'false',
      SettingKeys.transactionMode: AppConstants.modeReal,
      SettingKeys.demoDataLoaded: 'false',
      SettingKeys.backupReminderDays:
          '${AppConstants.defaultBackupReminderDays}',
    };

    for (final entry in defaultSettings.entries) {
      await db.insert(DatabaseTables.appSettings, <String, Object?>{
        'key': entry.key,
        'value': entry.value,
        'updated_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }

    for (var i = 0; i < defaultExpenseCategories.length; i++) {
      final categoryId = 'exp-cat-default-${i + 1}';
      await db.insert(DatabaseTables.expenseCategories, <String, Object?>{
        'id': categoryId,
        'name': defaultExpenseCategories[i],
        'is_default': 1,
        'is_active': 1,
        'created_at': now,
        'updated_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
  }

  /// Mengisi 2 kategori dan 6 produk demo secara opsional & idempoten.
  static Future<void> seedDemoData(DatabaseExecutor db) async {
    final now = DateFormatter.nowIsoUtc();

    const foodCategoryId = 'demo-cat-makanan';
    const drinkCategoryId = 'demo-cat-minuman';

    await db.insert(DatabaseTables.categories, <String, Object?>{
      'id': foodCategoryId,
      'name': 'Makanan',
      'sort_order': 1,
      'is_active': 1,
      'is_demo': 1,
      'created_at': now,
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);

    await db.insert(DatabaseTables.categories, <String, Object?>{
      'id': drinkCategoryId,
      'name': 'Minuman',
      'sort_order': 2,
      'is_active': 1,
      'is_demo': 1,
      'created_at': now,
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);

    final demoProducts = <Map<String, Object?>>[
      <String, Object?>{
        'id': 'demo-prod-bakso-jumbo',
        'category_id': foodCategoryId,
        'name': 'Bakso Jumbo',
        'selling_price': 20000,
        'hpp_amount': 10000,
        'hpp_method': AppConstants.hppMethodManual,
        'unit': 'porsi',
        'stock_mode': AppConstants.stockModeNone,
        'is_active': 1,
        'is_available': 1,
        'is_demo': 1,
        'created_at': now,
        'updated_at': now,
      },
      <String, Object?>{
        'id': 'demo-prod-bakso-biasa',
        'category_id': foodCategoryId,
        'name': 'Bakso Biasa',
        'selling_price': 15000,
        'hpp_amount': 7500,
        'hpp_method': AppConstants.hppMethodManual,
        'unit': 'porsi',
        'stock_mode': AppConstants.stockModeNone,
        'is_active': 1,
        'is_available': 1,
        'is_demo': 1,
        'created_at': now,
        'updated_at': now,
      },
      <String, Object?>{
        'id': 'demo-prod-mie-ayam',
        'category_id': foodCategoryId,
        'name': 'Mie Ayam',
        'selling_price': 12000,
        'hpp_amount': 6000,
        'hpp_method': AppConstants.hppMethodManual,
        'unit': 'porsi',
        'stock_mode': AppConstants.stockModeNone,
        'is_active': 1,
        'is_available': 1,
        'is_demo': 1,
        'created_at': now,
        'updated_at': now,
      },
      <String, Object?>{
        'id': 'demo-prod-es-teh',
        'category_id': drinkCategoryId,
        'name': 'Es Teh',
        'selling_price': 5000,
        'hpp_amount': 2000,
        'hpp_method': AppConstants.hppMethodManual,
        'unit': 'gelas',
        'stock_mode': AppConstants.stockModeNone,
        'is_active': 1,
        'is_available': 1,
        'is_demo': 1,
        'created_at': now,
        'updated_at': now,
      },
      <String, Object?>{
        'id': 'demo-prod-es-jeruk',
        'category_id': drinkCategoryId,
        'name': 'Es Jeruk',
        'selling_price': 7000,
        'hpp_amount': 3000,
        'hpp_method': AppConstants.hppMethodManual,
        'unit': 'gelas',
        'stock_mode': AppConstants.stockModeNone,
        'is_active': 1,
        'is_available': 1,
        'is_demo': 1,
        'created_at': now,
        'updated_at': now,
      },
      <String, Object?>{
        'id': 'demo-prod-air-mineral',
        'category_id': drinkCategoryId,
        'name': 'Air Mineral',
        'selling_price': 4000,
        'hpp_amount': 2000,
        'hpp_method': AppConstants.hppMethodManual,
        'unit': 'botol',
        'stock_mode': AppConstants.stockModeNone,
        'is_active': 1,
        'is_available': 1,
        'is_demo': 1,
        'created_at': now,
        'updated_at': now,
      },
    ];

    for (final product in demoProducts) {
      await db.insert(
        DatabaseTables.products,
        product,
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }

    await db.insert(DatabaseTables.appSettings, <String, Object?>{
      'key': SettingKeys.demoDataLoaded,
      'value': 'true',
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
