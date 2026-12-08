import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:usahaflow/core/constants/app_constants.dart';
import 'package:usahaflow/core/database/app_database.dart';
import 'package:usahaflow/core/exceptions/app_exception.dart';
import 'package:usahaflow/core/services/audit_log_service.dart';
import 'package:usahaflow/features/authentication/data/datasources/secure_key_value_store.dart';
import 'package:usahaflow/features/authentication/domain/services/pin_service.dart';
import 'package:usahaflow/features/onboarding/data/repositories/onboarding_repository.dart';
import 'package:usahaflow/features/onboarding/domain/entities/business_profile.dart';
import 'package:usahaflow/features/products/data/repositories/product_repository.dart';
import 'package:usahaflow/features/settings/data/repositories/settings_repository.dart';
import 'package:usahaflow/features/settings/domain/services/backup_restore_service.dart';

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    await initializeDateFormatting('id_ID', null);
  });

  group('SettingsRepository & BackupRestoreService', () {
    test('backup ZIP dengan WAL checkpoint & media, validasi korup, restore aman + auto-backup, dan resetAllData', () async {
      final tempDir = await Directory.systemTemp.createTemp('uf_phase7_');
      final dbDir = Directory(p.join(tempDir.path, 'db'));
      final mediaRoot = Directory(p.join(tempDir.path, 'docs'));
      final backupTarget = Directory(p.join(tempDir.path, 'backups_out'));
      await dbDir.create(recursive: true);
      await Directory(p.join(mediaRoot.path, 'media', 'logo'))
          .create(recursive: true);

      final dbPath = p.join(dbDir.path, AppConstants.databaseName);
      final appDb = AppDatabase(
        databaseFactory: databaseFactoryFfi,
        customPath: dbPath,
      );
      final secureStore = InMemorySecureStore();
      final audit = AuditLogService(appDb);
      final pinService = PinService(
        secureStore: secureStore,
        appDatabase: appDb,
        auditLogService: audit,
      );
      final onboardingRepo = OnboardingRepository(
        appDatabase: appDb,
        auditLogService: audit,
        pinService: pinService,
      );
      final settingsRepo = SettingsRepository(
        appDatabase: appDb,
        auditLogService: audit,
        pinService: pinService,
      );
      final productRepo = ProductRepository(
        appDatabase: appDb,
        auditLogService: audit,
      );
      final backupService = BackupRestoreService(
        appDatabase: appDb,
        auditLogService: audit,
      );

      addTearDown(() async {
        await appDb.close();
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      // 1. Setup usaha, PIN, logo media tiruan, dan produk demo
      final logoFile = File(p.join(mediaRoot.path, 'media', 'logo', 'l.png'));
      await logoFile.writeAsBytes(<int>[1, 2, 3, 4], flush: true);

      await onboardingRepo.completeOnboarding(
        OnboardingSubmission(
          businessName: 'Kedai Bakso Awal',
          ownerName: 'Budi',
          businessType: 'Bakso',
          logoPath: logoFile.path,
          initialCapital: 500000,
          enablePin: true,
          pin: '123456',
          loadDemoData: true,
        ),
      );

      await settingsRepo.updateBusinessProfile(
        businessName: 'Kedai Bakso Baru',
        ownerName: 'Budi Santoso',
        businessType: 'Warung Bakso',
        address: 'Jl. Merdeka 10',
        phone: '0812345',
        logoPath: logoFile.path,
      );
      await settingsRepo.updateTaxSettings(
        enabled: true,
        label: 'PB1',
        rateBps: 500,
      );
      await settingsRepo.updateBackupReminderDays(14);

      final prefsBefore = await settingsRepo.getPreferences();
      expect(prefsBefore.taxEnabled, isTrue);
      expect(prefsBefore.taxLabel, 'PB1');
      expect(prefsBefore.taxRateBps, 500);
      expect(prefsBefore.backupReminderDays, 14);

      // 2. Buat backup ZIP
      final backup = await backupService.createBackupZip(
        targetDirectory: backupTarget,
        mediaRootDirectory: mediaRoot,
      );
      expect(await backup.file.exists(), isTrue);
      expect(backup.mediaCount, 1);

      final validation = await backupService.validateBackupZip(backup.file);
      expect(validation.schemaVersion, AppConstants.databaseVersion);
      expect(validation.mediaCount, 1);

      // 3. Uji penolakan ZIP korup (SHA-256 tidak cocok)
      final originalZipBytes = await backup.file.readAsBytes();
      final corruptedZip = File(p.join(tempDir.path, 'corrupt.zip'));
      final decoded = ZipDecoder().decodeBytes(originalZipBytes);
      final tamperedArchive = Archive();
      for (final entry in decoded) {
        if (entry.name == 'manifest.json') {
          final manifest = jsonDecode(
            utf8.decode(entry.content as List<int>),
          ) as Map<String, Object?>;
          manifest['db_sha256'] = '00000000deadbeef';
          final tamperedBytes = utf8.encode(jsonEncode(manifest));
          tamperedArchive.addFile(
            ArchiveFile('manifest.json', tamperedBytes.length, tamperedBytes),
          );
        } else {
          tamperedArchive.addFile(entry);
        }
      }
      await corruptedZip.writeAsBytes(
        ZipEncoder().encode(tamperedArchive)!,
        flush: true,
      );
      await expectLater(
        () => backupService.validateBackupZip(corruptedZip),
        throwsA(isA<BackupException>()),
      );

      // 4. Ubah data aktif & hapus media, lalu Restore dari backup valid
      await settingsRepo.updateBusinessProfile(
        businessName: 'Nama Sementara Rusak',
        ownerName: 'X',
        businessType: 'X',
      );
      await logoFile.delete();

      final restoreRes = await backupService.restoreFromBackupZip(
        backup.file,
        safetyBackupDirectory: backupTarget,
        mediaRootDirectory: mediaRoot,
      );
      expect(await restoreRes.safetyBackupFile.exists(), isTrue);
      expect(restoreRes.mediaRestoredCount, 1);
      expect(await logoFile.exists(), isTrue);
      expect(await appDb.checkIntegrity(), isTrue);

      final restoredProfile = await onboardingRepo.getBusinessProfile();
      expect(restoredProfile?.businessName, 'Kedai Bakso Baru');
      final restoredProducts = await productRepo.getProducts();
      expect(restoredProducts.length, 6);

      // 5. Uji resetAllData menghapus seluruh data + PIN dan mengembalikan default
      await settingsRepo.resetAllData(
        resetPin: true,
        mediaRootDirectory: mediaRoot,
      );
      expect(await onboardingRepo.isOnboardingCompleted(), isFalse);
      expect(await pinService.isPinEnabled(), isFalse);
      expect(await productRepo.getProducts(), isEmpty);
      expect(await logoFile.exists(), isFalse);
    });
  });
}
