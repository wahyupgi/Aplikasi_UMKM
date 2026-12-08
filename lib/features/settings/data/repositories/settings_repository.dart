import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_schema.dart';
import '../../../../core/database/database_seeder.dart';
import '../../../../core/exceptions/app_exception.dart';
import '../../../../core/services/audit_log_service.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/utils/id_generator.dart';
import '../../../authentication/domain/services/pin_service.dart';
import '../../../onboarding/domain/entities/business_profile.dart';
import '../../domain/entities/settings_entities.dart';

/// Repository pengelolaan profil usaha, pengaturan pajak, pengingat backup,
/// serta reset data aplikasi secara terstruktur dan aman.
class SettingsRepository {
  SettingsRepository({
    required this._appDatabase,
    required this._auditLogService,
    required this._pinService,
  });

  final AppDatabase _appDatabase;
  final AuditLogService _auditLogService;
  final PinService _pinService;

  Future<AppPreferences> getPreferences() async {
    final taxEnabledRaw = await _appDatabase.getSetting(SettingKeys.taxEnabled);
    final taxLabelRaw = await _appDatabase.getSetting(SettingKeys.taxLabel);
    final taxRateRaw = await _appDatabase.getSetting(SettingKeys.taxRateBps);
    final reminderRaw = await _appDatabase.getSetting(
      SettingKeys.backupReminderDays,
    );
    final lastBackupRaw = await _appDatabase.getSetting(
      SettingKeys.lastBackupAt,
    );

    return AppPreferences(
      taxEnabled: taxEnabledRaw != 'false',
      taxLabel: (taxLabelRaw == null || taxLabelRaw.trim().isEmpty)
          ? AppConstants.defaultTaxLabel
          : taxLabelRaw.trim(),
      taxRateBps:
          int.tryParse(taxRateRaw ?? '') ?? AppConstants.defaultTaxRateBps,
      backupReminderDays:
          int.tryParse(reminderRaw ?? '') ??
          AppConstants.defaultBackupReminderDays,
      lastBackupAtIso: (lastBackupRaw == null || lastBackupRaw.trim().isEmpty)
          ? null
          : lastBackupRaw.trim(),
    );
  }

  Future<BusinessProfile> updateBusinessProfile({
    required String businessName,
    required String ownerName,
    required String businessType,
    String? address,
    String? phone,
    String? logoPath,
  }) async {
    final trimmedName = businessName.trim();
    final trimmedOwner = ownerName.trim();
    final trimmedType = businessType.trim();

    if (trimmedName.isEmpty) {
      throw const ValidationException('Nama usaha wajib diisi');
    }
    if (trimmedOwner.isEmpty) {
      throw const ValidationException('Nama pemilik wajib diisi');
    }
    if (trimmedType.isEmpty) {
      throw const ValidationException('Jenis usaha wajib diisi');
    }

    final cleanAddress = _nullIfBlank(address);
    final cleanPhone = _nullIfBlank(phone);
    final cleanLogo = _nullIfBlank(logoPath);
    final isoNow = DateFormatter.nowIsoUtc();

    late BusinessProfile result;

    await _appDatabase.runInTransaction((txn) async {
      final existing = await txn.query(
        DatabaseTables.businessProfiles,
        orderBy: 'created_at ASC',
        limit: 1,
      );

      if (existing.isEmpty) {
        final newId = IdGenerator.newUuid();
        await txn.insert(DatabaseTables.businessProfiles, <String, Object?>{
          'id': newId,
          'business_name': trimmedName,
          'owner_name': trimmedOwner,
          'business_type': trimmedType,
          'address': cleanAddress,
          'phone': cleanPhone,
          'logo_path': cleanLogo,
          'created_at': isoNow,
          'updated_at': isoNow,
        });
        result = BusinessProfile(
          id: newId,
          businessName: trimmedName,
          ownerName: trimmedOwner,
          businessType: trimmedType,
          address: cleanAddress,
          phone: cleanPhone,
          logoPath: cleanLogo,
          createdAt: isoNow,
          updatedAt: isoNow,
        );
      } else {
        final id = existing.first['id'] as String;
        final createdAt = existing.first['created_at'] as String;
        await txn.update(
          DatabaseTables.businessProfiles,
          <String, Object?>{
            'business_name': trimmedName,
            'owner_name': trimmedOwner,
            'business_type': trimmedType,
            'address': cleanAddress,
            'phone': cleanPhone,
            'logo_path': cleanLogo,
            'updated_at': isoNow,
          },
          where: 'id = ?',
          whereArgs: <Object?>[id],
        );
        result = BusinessProfile(
          id: id,
          businessName: trimmedName,
          ownerName: trimmedOwner,
          businessType: trimmedType,
          address: cleanAddress,
          phone: cleanPhone,
          logoPath: cleanLogo,
          createdAt: createdAt,
          updatedAt: isoNow,
        );
      }

      await _auditLogService.log(
        action: 'BUSINESS_PROFILE_UPDATED',
        entityType: 'BUSINESS_PROFILE',
        entityId: result.id,
        summary: 'Profil usaha "$trimmedName" diperbarui',
        executor: txn,
      );
    });

    return result;
  }

  Future<void> updateTaxSettings({
    required bool enabled,
    required String label,
    required int rateBps,
  }) async {
    final trimmedLabel = label.trim();
    if (trimmedLabel.isEmpty) {
      throw const ValidationException('Label pajak tidak boleh kosong');
    }
    if (rateBps < 0 || rateBps > AppConstants.basisPointsScale) {
      throw const ValidationException(
        'Tarif pajak harus berada di antara 0% hingga 100%',
      );
    }

    final isoNow = DateFormatter.nowIsoUtc();
    await _appDatabase.setSetting(
      SettingKeys.taxEnabled,
      enabled ? 'true' : 'false',
      updatedAtIso: isoNow,
    );
    await _appDatabase.setSetting(
      SettingKeys.taxLabel,
      trimmedLabel,
      updatedAtIso: isoNow,
    );
    await _appDatabase.setSetting(
      SettingKeys.taxRateBps,
      rateBps.toString(),
      updatedAtIso: isoNow,
    );

    await _auditLogService.log(
      action: 'TAX_SETTINGS_UPDATED',
      entityType: 'SETTINGS',
      summary:
          'Pengaturan pajak diperbarui (${enabled ? 'aktif' : 'nonaktif'}, $trimmedLabel ${rateBps / 100}%)',
    );
  }

  Future<void> updateBackupReminderDays(int days) async {
    if (days < 0 || days > 365) {
      throw const ValidationException(
        'Interval pengingat backup harus antara 0 hingga 365 hari',
      );
    }
    await _appDatabase.setSetting(
      SettingKeys.backupReminderDays,
      days.toString(),
      updatedAtIso: DateFormatter.nowIsoUtc(),
    );
    await _auditLogService.log(
      action: 'BACKUP_REMINDER_UPDATED',
      entityType: 'SETTINGS',
      summary: 'Pengingat backup diatur menjadi $days hari',
    );
  }

  /// Menghapus seluruh data transaksi, produk, bahan baku, keuangan, dan profil,
  /// lalu mengembalikan pengaturan awal & 9 kategori pengeluaran bawaan.
  Future<void> resetAllData({
    bool resetPin = true,
    Directory? mediaRootDirectory,
  }) async {
    const deleteOrder = <String>[
      DatabaseTables.transactionReversals,
      DatabaseTables.payments,
      DatabaseTables.paymentSessions,
      DatabaseTables.transactionItems,
      DatabaseTables.transactions,
      DatabaseTables.stockMovements,
      DatabaseTables.purchaseItems,
      DatabaseTables.purchases,
      DatabaseTables.productRecipes,
      DatabaseTables.products,
      DatabaseTables.categories,
      DatabaseTables.ingredients,
      DatabaseTables.suppliers,
      DatabaseTables.expenses,
      DatabaseTables.expenseCategories,
      DatabaseTables.otherIncomes,
      DatabaseTables.capitalMovements,
      DatabaseTables.cashMovements,
      DatabaseTables.businessProfiles,
      DatabaseTables.auditLogs,
      DatabaseTables.appSettings,
    ];

    await _appDatabase.runInTransaction((txn) async {
      for (final table in deleteOrder) {
        await txn.delete(table);
      }
      await DatabaseSeeder.seedDefaults(txn);
      await _auditLogService.log(
        action: 'DATA_RESET',
        entityType: 'SYSTEM',
        summary: 'Seluruh data aplikasi direset ke kondisi awal',
        executor: txn,
      );
    });

    if (resetPin) {
      await _pinService.clearAllPinData();
    }

    try {
      final rootDir =
          mediaRootDirectory ?? await getApplicationDocumentsDirectory();
      final mediaDir = Directory(p.join(rootDir.path, 'media'));
      if (await mediaDir.exists()) {
        await mediaDir.delete(recursive: true);
      }
    } catch (_) {
      // Abaikan apabila platform dokumen tidak tersedia di lingkungan test.
    }
  }

  static String? _nullIfBlank(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    return value.trim();
  }
}
