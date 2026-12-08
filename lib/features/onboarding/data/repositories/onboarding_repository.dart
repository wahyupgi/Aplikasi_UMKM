import 'package:sqflite/sqflite.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_schema.dart';
import '../../../../core/database/database_seeder.dart';
import '../../../../core/exceptions/app_exception.dart';
import '../../../../core/services/audit_log_service.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/utils/id_generator.dart';
import '../../../../core/utils/validators.dart';
import '../../../authentication/domain/services/pin_service.dart';
import '../../domain/entities/business_profile.dart';

/// Repository profil usaha dan proses onboarding awal offline.
class OnboardingRepository {
  OnboardingRepository({
    required this._appDatabase,
    required this._auditLogService,
    required this._pinService,
  });

  final AppDatabase _appDatabase;
  final AuditLogService _auditLogService;
  final PinService _pinService;

  Future<BusinessProfile?> getBusinessProfile() async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      DatabaseTables.businessProfiles,
      orderBy: 'created_at ASC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return BusinessProfile.fromMap(rows.first);
  }

  Future<bool> isOnboardingCompleted() async {
    final flag = await _appDatabase.getSetting(SettingKeys.onboardingCompleted);
    if (flag != 'true') return false;
    final profile = await getBusinessProfile();
    return profile != null;
  }

  Future<BusinessProfile> completeOnboarding(
    OnboardingSubmission input, {
    DateTime? now,
  }) async {
    final trimmedName = input.businessName.trim();
    final trimmedOwner = input.ownerName.trim();
    final trimmedType = input.businessType.trim();

    if (trimmedName.isEmpty) {
      throw const ValidationException('Nama usaha wajib diisi');
    }
    if (trimmedOwner.isEmpty) {
      throw const ValidationException('Nama pemilik wajib diisi');
    }
    if (trimmedType.isEmpty) {
      throw const ValidationException('Jenis usaha wajib diisi');
    }
    if (input.initialCapital < 0) {
      throw const ValidationException('Modal awal tidak boleh negatif');
    }
    if (input.taxRateBps < 0 ||
        input.taxRateBps > AppConstants.basisPointsScale) {
      throw const ValidationException(
        'Persentase pajak harus antara 0% - 100%',
      );
    }
    if (input.enablePin) {
      final pinError = Validators.sixDigitPin(input.pin);
      if (pinError != null) {
        throw ValidationException(pinError);
      }
    }

    final currentDate = now ?? DateTime.now();
    final isoNow = DateFormatter.nowIsoUtc();
    final businessDate = DateFormatter.toIsoDate(currentDate);
    final profile = BusinessProfile(
      id: IdGenerator.newUuid(),
      businessName: trimmedName,
      ownerName: trimmedOwner,
      businessType: trimmedType,
      address: _nullIfBlank(input.address),
      phone: _nullIfBlank(input.phone),
      logoPath: _nullIfBlank(input.logoPath),
      createdAt: isoNow,
      updatedAt: isoNow,
    );

    final effectiveTaxLabel = input.taxLabel.trim().isEmpty
        ? AppConstants.defaultTaxLabel
        : input.taxLabel.trim();

    await _appDatabase.runInTransaction((txn) async {
      await txn.delete(DatabaseTables.businessProfiles);
      await txn.insert(
        DatabaseTables.businessProfiles,
        profile.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      final settingsUpdates = <String, String>{
        SettingKeys.onboardingCompleted: 'true',
        SettingKeys.taxEnabled: input.taxEnabled ? 'true' : 'false',
        SettingKeys.taxLabel: effectiveTaxLabel,
        SettingKeys.taxRateBps: '${input.taxRateBps}',
      };
      for (final entry in settingsUpdates.entries) {
        await txn.insert(DatabaseTables.appSettings, <String, Object?>{
          'key': entry.key,
          'value': entry.value,
          'updated_at': isoNow,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }

      if (input.initialCapital > 0) {
        final capitalId = IdGenerator.newUuid();
        await txn.insert(DatabaseTables.capitalMovements, <String, Object?>{
          'id': capitalId,
          'movement_type': 'INITIAL',
          'movement_date': businessDate,
          'amount': input.initialCapital,
          'notes': 'Modal awal usaha',
          'created_at': isoNow,
          'updated_at': isoNow,
        });
        await txn.insert(DatabaseTables.cashMovements, <String, Object?>{
          'id': IdGenerator.newUuid(),
          'movement_date': businessDate,
          'direction': 'IN',
          'source_type': 'CAPITAL_IN',
          'source_id': capitalId,
          'amount': input.initialCapital,
          'description': 'Setoran modal awal usaha',
          'is_simulation': 0,
          'created_at': isoNow,
        });
      }

      if (input.loadDemoData) {
        await DatabaseSeeder.seedDemoData(txn);
      }

      await _auditLogService.log(
        action: 'ONBOARDING_COMPLETED',
        entityType: 'BUSINESS_PROFILE',
        entityId: profile.id,
        summary: 'Profil usaha "${profile.businessName}" dibuat',
        metadata: <String, Object?>{
          'initial_capital': input.initialCapital,
          'tax_enabled': input.taxEnabled,
          'tax_rate_bps': input.taxRateBps,
          'load_demo_data': input.loadDemoData,
        },
        executor: txn,
      );
    });

    if (input.enablePin && input.pin != null) {
      await _pinService.setNewPin(input.pin!);
    }

    return profile;
  }

  static String? _nullIfBlank(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    return value.trim();
  }
}
