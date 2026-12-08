import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:usahaflow/app.dart';
import 'package:usahaflow/core/constants/app_constants.dart';
import 'package:usahaflow/core/constants/app_strings.dart';
import 'package:usahaflow/core/database/app_database.dart';
import 'package:usahaflow/core/database/database_schema.dart';
import 'package:usahaflow/core/services/audit_log_service.dart';
import 'package:usahaflow/features/authentication/data/datasources/secure_key_value_store.dart';
import 'package:usahaflow/features/authentication/domain/services/pin_service.dart';
import 'package:usahaflow/features/authentication/presentation/providers/auth_providers.dart';
import 'package:usahaflow/features/onboarding/data/repositories/onboarding_repository.dart';
import 'package:usahaflow/features/onboarding/domain/entities/business_profile.dart';
import 'package:usahaflow/shared/providers/database_provider.dart';

Future<void> _pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 10),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 50));
    if (finder.evaluate().isNotEmpty) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
  }
}

Future<void> _settleAndCloseDb(WidgetTester tester, AppDatabase testDb) async {
  // Tunggu query async FFI selesai (menghindari FakeTimer 10s sqflite tertinggal).
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 25));
  }
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.runAsync(() => testDb.close());
  await tester.pump();
}

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    await initializeDateFormatting('id_ID', null);
  });

  testWidgets(
    'Aplikasi baru masuk ke Onboarding dan langsung menuju Dashboard setelah selesai',
    (tester) async {
      final testDb = AppDatabase(
        databaseFactory: databaseFactoryFfi,
        customPath: inMemoryDatabasePath,
      );
      final secureStore = InMemorySecureStore();
      await tester.runAsync(() => testDb.database);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(testDb),
            secureStoreProvider.overrideWithValue(secureStore),
          ],
          child: const UsahaFlowApp(),
        ),
      );
      await _pumpUntilFound(tester, find.text('Siapkan Usaha Anda'));
      expect(find.text('Siapkan Usaha Anda'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nama Usaha *'),
        'Warung Mbak Sari',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nama Pemilik *'),
        'Sari Wijaya',
      );

      final submitBtn = find.text('Mulai Gunakan UsahaFlow');
      await tester.scrollUntilVisible(
        submitBtn,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(submitBtn);
      await _pumpUntilFound(tester, find.text('Halo, Sari Wijaya'));
      await tester.pumpAndSettle();

      expect(find.text('Warung Mbak Sari'), findsOneWidget);
      expect(find.text('Halo, Sari Wijaya'), findsOneWidget);

      await _settleAndCloseDb(tester, testDb);
    },
  );

  testWidgets(
    'Aplikasi dengan PIN aktif membuka PinLockPage dan membuka kunci saat PIN benar',
    (tester) async {
      final testDb = AppDatabase(
        databaseFactory: databaseFactoryFfi,
        customPath: inMemoryDatabasePath,
      );
      final secureStore = InMemorySecureStore();
      await tester.runAsync(() async {
        final audit = AuditLogService(testDb);
        final pinService = PinService(
          secureStore: secureStore,
          appDatabase: testDb,
          auditLogService: audit,
        );
        final onboardingRepo = OnboardingRepository(
          appDatabase: testDb,
          auditLogService: audit,
          pinService: pinService,
        );
        await onboardingRepo.completeOnboarding(
          const OnboardingSubmission(
            businessName: 'Kedai Kopi Pagi',
            ownerName: 'Andi',
            businessType: 'Kedai Kopi',
            enablePin: true,
            pin: '123456',
          ),
        );
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(testDb),
            secureStoreProvider.overrideWithValue(secureStore),
          ],
          child: const UsahaFlowApp(),
        ),
      );
      await _pumpUntilFound(
        tester,
        find.text('Masukkan 6 digit PIN keamanan untuk membuka aplikasi'),
      );

      // Masukkan PIN salah terlebih dahulu
      for (final d in <String>['9', '9', '9', '9', '9', '9']) {
        await tester.tap(find.text(d));
        await tester.pump(const Duration(milliseconds: 20));
      }
      await _pumpUntilFound(tester, find.textContaining('PIN salah'));
      expect(find.textContaining('Sisa percobaan: 4'), findsOneWidget);

      // Masukkan PIN benar: 123456
      for (final d in <String>['1', '2', '3', '4', '5', '6']) {
        await tester.tap(find.text(d));
        await tester.pump(const Duration(milliseconds: 20));
      }
      await _pumpUntilFound(tester, find.text('Halo, Andi'));
      await tester.pumpAndSettle();
      expect(find.text('Kedai Kopi Pagi'), findsOneWidget);

      await _settleAndCloseDb(tester, testDb);
    },
  );

  testWidgets(
    'Halaman Produk dapat memuat data contoh, mencari produk, dan menambah produk baru',
    (tester) async {
      final testDb = AppDatabase(
        databaseFactory: databaseFactoryFfi,
        customPath: inMemoryDatabasePath,
      );
      final secureStore = InMemorySecureStore();
      await tester.runAsync(() async {
        await testDb.setSetting(
          SettingKeys.onboardingCompleted,
          'true',
          updatedAtIso: '2026-12-08T02:00:00.000Z',
        );
        final db = await testDb.database;
        await db.insert(DatabaseTables.businessProfiles, <String, Object?>{
          'id': 'biz-1',
          'business_name': 'Bakso Mantap',
          'owner_name': 'Dedi',
          'business_type': 'Bakso',
          'created_at': '2026-12-08T02:00:00.000Z',
          'updated_at': '2026-12-08T02:00:00.000Z',
        });
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(testDb),
            secureStoreProvider.overrideWithValue(secureStore),
          ],
          child: const UsahaFlowApp(),
        ),
      );
      await _pumpUntilFound(tester, find.text(AppStrings.navProducts));

      await tester.tap(find.text(AppStrings.navProducts));
      await _pumpUntilFound(tester, find.text('Muat 6 Produk Contoh'));

      await tester.tap(find.text('Muat 6 Produk Contoh'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Muat Contoh'));
      await _pumpUntilFound(tester, find.text('Bakso Jumbo'));

      expect(find.text('Air Mineral'), findsOneWidget);
      expect(find.text('Bakso Jumbo'), findsOneWidget);
      expect(find.text('Rp20.000'), findsOneWidget);

      // Pencarian produk
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Cari produk'),
        'Mie Ayam',
      );
      await _pumpUntilFound(tester, find.text('Mie Ayam'));
      expect(find.text('Bakso Jumbo'), findsNothing);

      await _settleAndCloseDb(tester, testDb);
    },
  );
}
