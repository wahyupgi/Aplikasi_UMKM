import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:usahaflow/core/constants/app_constants.dart';
import 'package:usahaflow/core/database/app_database.dart';
import 'package:usahaflow/core/database/database_schema.dart';
import 'package:usahaflow/core/services/audit_log_service.dart';
import 'package:usahaflow/features/authentication/data/datasources/secure_key_value_store.dart';
import 'package:usahaflow/features/authentication/domain/services/pin_service.dart';
import 'package:usahaflow/features/onboarding/data/repositories/onboarding_repository.dart';
import 'package:usahaflow/features/onboarding/domain/entities/business_profile.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  late AppDatabase appDb;
  late InMemorySecureStore secureStore;
  late PinService pinService;
  late OnboardingRepository repo;

  setUp(() {
    appDb = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    secureStore = InMemorySecureStore();
    final audit = AuditLogService(appDb);
    pinService = PinService(
      secureStore: secureStore,
      appDatabase: appDb,
      auditLogService: audit,
    );
    repo = OnboardingRepository(
      appDatabase: appDb,
      auditLogService: audit,
      pinService: pinService,
    );
  });

  tearDown(() async {
    await appDb.close();
  });

  test('completeOnboarding menyimpan profil, pajak, modal awal ke capital+cash (bukan transaksi), dan opsi data demo', () async {
    expect(await repo.isOnboardingCompleted(), isFalse);

    final profile = await repo.completeOnboarding(
      const OnboardingSubmission(
        businessName: 'Bakso Nusantara',
        ownerName: 'Budi Santoso',
        businessType: 'Bakso & Mie Ayam',
        address: 'Jl. Merdeka No. 1',
        phone: '08123456789',
        initialCapital: 500000,
        taxEnabled: true,
        taxLabel: 'PB1',
        taxRateBps: 1000,
        enablePin: true,
        pin: '654321',
        loadDemoData: true,
      ),
      now: DateTime(2026, 12, 8, 9, 0),
    );

    expect(profile.businessName, 'Bakso Nusantara');
    expect(await repo.isOnboardingCompleted(), isTrue);
    expect(await pinService.isPinEnabled(), isTrue);
    expect((await pinService.verifyPin('654321')).isSuccess, isTrue);

    expect(await appDb.getSetting(SettingKeys.taxLabel), 'PB1');
    expect(await appDb.getSetting(SettingKeys.taxRateBps), '1000');

    final db = await appDb.database;
    final capitals = await db.query(DatabaseTables.capitalMovements);
    expect(capitals.length, 1);
    expect(capitals.first['movement_type'], 'INITIAL');
    expect(capitals.first['amount'], 500000);

    final cash = await db.query(DatabaseTables.cashMovements);
    expect(cash.length, 1);
    expect(cash.first['source_type'], 'CAPITAL_IN');
    expect(cash.first['amount'], 500000);

    // Modal awal tidak boleh masuk tabel penjualan (transactions)
    final txns = await db.query(DatabaseTables.transactions);
    expect(txns, isEmpty);

    // Data demo dimuat karena loadDemoData = true
    final products = await db.query(DatabaseTables.products);
    expect(products.length, 6);
  });
}
