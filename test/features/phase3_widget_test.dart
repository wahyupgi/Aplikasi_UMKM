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
import 'package:usahaflow/core/database/database_seeder.dart';
import 'package:usahaflow/features/authentication/data/datasources/secure_key_value_store.dart';
import 'package:usahaflow/features/authentication/presentation/providers/auth_providers.dart';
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

Future<AppDatabase> _prepareSeededAppDb(WidgetTester tester) async {
  final testDb = AppDatabase(
    databaseFactory: databaseFactoryFfi,
    customPath: inMemoryDatabasePath,
  );
  await tester.runAsync(() async {
    await testDb.setSetting(
      SettingKeys.onboardingCompleted,
      'true',
      updatedAtIso: '2026-12-08T02:00:00.000Z',
    );
    final db = await testDb.database;
    await db.insert(DatabaseTables.businessProfiles, <String, Object?>{
      'id': 'biz-pos-test',
      'business_name': 'Bakso Nusantara',
      'owner_name': 'Budi',
      'business_type': 'Bakso',
      'created_at': '2026-12-08T02:00:00.000Z',
      'updated_at': '2026-12-08T02:00:00.000Z',
    });
    await DatabaseSeeder.seedDemoData(db);
  });
  return testDb;
}

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    await initializeDateFormatting('id_ID', null);
  });

  testWidgets(
    'Alur Kasir -> Cash Payment (Bakso Jumbo + Es Teh) -> Struk Digital tanpa HPP',
    (tester) async {
      final testDb = await _prepareSeededAppDb(tester);
      addTearDown(() async {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pump();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await tester.runAsync(() => testDb.close());
      });
      final secureStore = InMemorySecureStore();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(testDb),
            secureStoreProvider.overrideWithValue(secureStore),
          ],
          child: const UsahaFlowApp(),
        ),
      );
      await _pumpUntilFound(tester, find.text(AppStrings.navCashier));

      await tester.tap(find.text(AppStrings.navCashier));
      await _pumpUntilFound(tester, find.text('Bakso Jumbo'));

      // Tambah Bakso Jumbo (Rp20.000) + Es Teh (Rp5.000)
      await tester.tap(find.text('Bakso Jumbo'));
      await tester.pump();
      await tester.drag(find.byType(GridView), const Offset(0, -180));
      await tester.pump();
      await tester.tap(find.text('Es Teh'));
      await tester.pump();

      // Subtotal 25.000 + Pajak 10% (2.500) = 27.500
      expect(find.text('2 item dipilih'), findsOneWidget);
      expect(find.text('Rp27.500'), findsOneWidget);

      await tester.tap(find.text('Checkout'));
      await tester.pumpAndSettle();
      expect(find.text('Keranjang & Checkout'), findsOneWidget);

      final cashBtn = find.text('Bayar Tunai (Cash)');
      await tester.ensureVisible(cashBtn);
      await tester.tap(cashBtn);
      await tester.pumpAndSettle();
      expect(find.text('Pembayaran Tunai (Cash)'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).last, '30000');
      await tester.pump();
      expect(find.text('Rp2.500'), findsOneWidget); // kembalian

      final finishBtn = find.text('Selesaikan Pembayaran');
      await tester.ensureVisible(finishBtn);
      await tester.tap(finishBtn);
      await _pumpUntilFound(tester, find.text('BAKSO NUSANTARA'));

      expect(find.text('BAKSO NUSANTARA'), findsOneWidget);
      expect(find.text('Terima Kasih'), findsOneWidget);
      // Struk pelanggan tidak boleh menampilkan HPP atau Laba Kotor
      expect(find.textContaining('HPP'), findsNothing);
      expect(find.textContaining('Laba'), findsNothing);
    },
  );

  testWidgets(
    'Alur QRIS Simulasi menampilkan peringatan, regenerate QR, dan struk watermark simulasi',
    (tester) async {
      final testDb = await _prepareSeededAppDb(tester);
      addTearDown(() async {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pump();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await tester.runAsync(() => testDb.close());
      });
      final secureStore = InMemorySecureStore();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(testDb),
            secureStoreProvider.overrideWithValue(secureStore),
          ],
          child: const UsahaFlowApp(),
        ),
      );
      await _pumpUntilFound(tester, find.text(AppStrings.navCashier));

      await tester.tap(find.text(AppStrings.navCashier));
      await _pumpUntilFound(tester, find.text('Bakso Jumbo'));

      await tester.tap(find.text('Bakso Jumbo'));
      await tester.pump();
      await tester.tap(find.text('Checkout'));
      await tester.pumpAndSettle();

      final qrisBtn = find.text('QRIS Simulasi');
      await tester.ensureVisible(qrisBtn);
      await tester.tap(qrisBtn);
      await _pumpUntilFound(tester, find.text('QRIS SIMULASI'));

      expect(find.text('QRIS SIMULASI'), findsOneWidget);
      expect(find.text('Bukan QRIS pembayaran asli'), findsOneWidget);
      expect(find.textContaining('USAHAFLOW-DEMO|TXN:'), findsOneWidget);

      final simSuccessBtn = find.text('Simulasikan Pembayaran Berhasil');
      await tester.scrollUntilVisible(
        simSuccessBtn,
        300,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.ensureVisible(simSuccessBtn);
      await tester.pumpAndSettle();
      await tester.tap(simSuccessBtn);
      await _pumpUntilFound(
        tester,
        find.text('SIMULASI — BUKAN BUKTI PEMBAYARAN'),
      );

      expect(find.text('SIMULASI — BUKAN BUKTI PEMBAYARAN'), findsOneWidget);
    },
  );

  testWidgets('Kartu menu kasir menampilkan tombol stepper - / +', (
    tester,
  ) async {
    final testDb = await _prepareSeededAppDb(tester);
    addTearDown(() async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.runAsync(() => testDb.close());
    });
    final secureStore = InMemorySecureStore();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(testDb),
          secureStoreProvider.overrideWithValue(secureStore),
        ],
        child: const UsahaFlowApp(),
      ),
    );
    await _pumpUntilFound(tester, find.text(AppStrings.navCashier));

    await tester.tap(find.text(AppStrings.navCashier));
    await _pumpUntilFound(tester, find.text('Bakso Jumbo'));

    // Klik kartu menu Bakso Jumbo -> muncul tombol - / + dan jumlah 1
    await tester.tap(find.text('Bakso Jumbo'));
    await tester.pump();

    expect(find.text('1'), findsOneWidget);
    expect(find.byTooltip('Tambah Bakso Jumbo'), findsOneWidget);
    expect(find.byTooltip('Kurangi Bakso Jumbo'), findsOneWidget);
    expect(find.text('1 item dipilih'), findsOneWidget);

    // Tekan tombol + -> naik ke 2
    await tester.tap(find.byTooltip('Tambah Bakso Jumbo'));
    await tester.pump();

    expect(find.text('2'), findsOneWidget);
    expect(find.text('2 item dipilih'), findsOneWidget);

    // Tekan tombol - -> kembali ke 1
    await tester.tap(find.byTooltip('Kurangi Bakso Jumbo'));
    await tester.pump();

    expect(find.text('1'), findsOneWidget);
    expect(find.text('1 item dipilih'), findsOneWidget);

    // Tekan tombol - sekali lagi -> terhapus dari keranjang
    await tester.tap(find.byTooltip('Kurangi Bakso Jumbo'));
    await tester.pump();

    expect(find.byTooltip('Kurangi Bakso Jumbo'), findsNothing);
    expect(find.text('Checkout'), findsNothing);
  });
}
