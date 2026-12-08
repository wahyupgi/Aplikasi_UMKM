import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:usahaflow/core/constants/app_constants.dart';
import 'package:usahaflow/core/database/app_database.dart';
import 'package:usahaflow/core/exceptions/app_exception.dart';
import 'package:usahaflow/core/services/audit_log_service.dart';
import 'package:usahaflow/features/authentication/data/datasources/secure_key_value_store.dart';
import 'package:usahaflow/features/authentication/domain/services/pin_service.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  late AppDatabase appDb;
  late InMemorySecureStore secureStore;
  late PinService pinService;

  setUp(() {
    appDb = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    secureStore = InMemorySecureStore();
    pinService = PinService(
      secureStore: secureStore,
      appDatabase: appDb,
      auditLogService: AuditLogService(appDb),
    );
  });

  tearDown(() async {
    await appDb.close();
  });

  test('menyimpan PIN dalam bentuk hash + salt (bukan plaintext)', () async {
    await pinService.setNewPin('123456');

    expect(await pinService.isPinEnabled(), isTrue);
    expect(await appDb.getSetting(SettingKeys.pinEnabled), 'true');

    final snapshot = secureStore.debugSnapshot;
    expect(snapshot.values.any((v) => v.contains('123456')), isFalse);
    expect(snapshot['uf_pin_salt'], isNotNull);
    expect(snapshot['uf_pin_hash'], isNotNull);
  });

  test('menolak PIN tidak valid bukan 6 digit angka', () async {
    await expectLater(
      () => pinService.setNewPin('12345'),
      throwsA(isA<ValidationException>()),
    );
    await expectLater(
      () => pinService.setNewPin('12ab56'),
      throwsA(isA<ValidationException>()),
    );
  });

  test('memverifikasi PIN benar dan membatasi 5 percobaan gagal', () async {
    await pinService.setNewPin('246810');
    final t0 = DateTime(2026, 12, 8, 10, 0, 0);

    final ok = await pinService.verifyPin('246810', now: t0);
    expect(ok.isSuccess, isTrue);

    for (var attempt = 1; attempt <= 4; attempt++) {
      final res = await pinService.verifyPin('000000', now: t0);
      expect(res.status, PinVerifyStatus.invalidPin);
      expect(res.remainingAttempts, 5 - attempt);
    }

    // Percobaan ke-5 memicu lockout 30 detik
    final locked = await pinService.verifyPin('000000', now: t0);
    expect(locked.status, PinVerifyStatus.lockedOut);
    expect(locked.lockoutRemaining.inSeconds, 30);

    // Meski PIN benar saat masih terkunci, tetap ditolak
    final stillLocked = await pinService.verifyPin(
      '246810',
      now: t0.add(const Duration(seconds: 10)),
    );
    expect(stillLocked.status, PinVerifyStatus.lockedOut);

    // Setelah masa tunggu selesai, PIN benar berhasil membuka kunci
    final unlocked = await pinService.verifyPin(
      '246810',
      now: t0.add(const Duration(seconds: 31)),
    );
    expect(unlocked.isSuccess, isTrue);
  });

  test('ubah PIN dan nonaktifkan PIN memverifikasi PIN lama', () async {
    await pinService.setNewPin('112233');

    final wrongChange = await pinService.changePin(
      currentPin: '999999',
      newPin: '445566',
    );
    expect(wrongChange.status, PinVerifyStatus.invalidPin);

    final okChange = await pinService.changePin(
      currentPin: '112233',
      newPin: '445566',
    );
    expect(okChange.isSuccess, isTrue);
    expect((await pinService.verifyPin('112233')).isSuccess, isFalse);
    expect((await pinService.verifyPin('445566')).isSuccess, isTrue);

    final disabled = await pinService.disablePin(currentPin: '445566');
    expect(disabled.isSuccess, isTrue);
    expect(await pinService.isPinEnabled(), isFalse);
    expect(await appDb.getSetting(SettingKeys.pinEnabled), 'false');
  });
}
