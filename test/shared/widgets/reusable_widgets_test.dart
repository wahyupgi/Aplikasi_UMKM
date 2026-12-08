import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:usahaflow/app.dart';
import 'package:usahaflow/core/constants/app_constants.dart';
import 'package:usahaflow/core/constants/app_strings.dart';
import 'package:usahaflow/core/database/app_database.dart';
import 'package:usahaflow/core/database/database_schema.dart';
import 'package:usahaflow/core/theme/app_theme.dart';
import 'package:usahaflow/features/authentication/data/datasources/secure_key_value_store.dart';
import 'package:usahaflow/features/authentication/presentation/providers/auth_providers.dart';
import 'package:usahaflow/shared/providers/database_provider.dart';
import 'package:usahaflow/shared/widgets/shared_widgets.dart';

Future<void> _pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 5),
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

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    await initializeDateFormatting('id_ID', null);
  });

  testWidgets('UsahaFlowApp merender 5 tab navigasi utama dan menyimpan tema', (
    tester,
  ) async {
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
        'id': 'biz-shell-test',
        'business_name': 'Usaha Uji',
        'owner_name': 'Pemilik Uji',
        'business_type': 'Kuliner',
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
    await _pumpUntilFound(tester, find.text(AppStrings.navHome));

    expect(find.text(AppStrings.navHome), findsOneWidget);
    expect(find.text(AppStrings.navProducts), findsOneWidget);
    expect(find.text(AppStrings.navCashier), findsOneWidget);
    expect(find.text(AppStrings.navReports), findsOneWidget);
    expect(find.text(AppStrings.navProfile), findsOneWidget);

    await tester.tap(find.text(AppStrings.navProducts));
    await _pumpUntilFound(tester, find.text('Belum Ada Produk'));
    expect(find.text('Belum Ada Produk'), findsOneWidget);

    await tester.tap(find.text(AppStrings.navCashier));
    await _pumpUntilFound(tester, find.text('Belum Ada Produk Siap Jual'));
    expect(find.text('Belum Ada Produk Siap Jual'), findsOneWidget);

    await tester.tap(find.text(AppStrings.navReports));
    await _pumpUntilFound(tester, find.text('Omzet Periode'));
    expect(find.text('Laporan Aktual'), findsOneWidget);

    await tester.tap(find.text(AppStrings.navProfile));
    await _pumpUntilFound(tester, find.text('Keamanan PIN Lokal'));

    await tester.scrollUntilVisible(
      find.text('Tampilan Aplikasi'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(find.text('Gelap'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Gelap'));
    await tester.pump(const Duration(milliseconds: 50));
    String? savedTheme;
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump(const Duration(milliseconds: 25));
      savedTheme = await tester.runAsync<String?>(
        () => testDb.getSetting(SettingKeys.themeMode),
      );
      if (savedTheme == 'dark') break;
    }
    expect(savedTheme, 'dark');

    await tester.drag(find.byType(Scrollable).last, const Offset(0, -400));
    await _pumpUntilFound(tester, find.text('21 tabel'));
    expect(find.text('Status Database Lokal'), findsOneWidget);
    expect(find.text('21 tabel'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.runAsync(() => testDb.close());
  });

  testWidgets(
    'Reusable widgets merender dengan benar dan memproses interaksi',
    (tester) async {
      var tapped = false;
      var lastAmount = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: <Widget>[
                  AppPrimaryButton(
                    label: 'Simpan Transaksi',
                    onPressed: () => tapped = true,
                  ),
                  const SizedBox(height: 12),
                  AppCurrencyField(
                    label: 'Uang Diterima',
                    onAmountChanged: (val) => lastAmount = val,
                  ),
                  const SizedBox(height: 12),
                  const AppFinancialSummaryCard(
                    title: 'Omzet Hari Ini',
                    amount: 27500,
                    icon: Icons.payments_outlined,
                  ),
                  const SizedBox(height: 12),
                  const AppProductCard(
                    name: 'Bakso Jumbo',
                    sellingPrice: 20000,
                    unit: 'porsi',
                    categoryName: 'Makanan',
                    imagePath: '/tmp/bakso_test.jpg',
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.text('Simpan Transaksi'), findsOneWidget);
      expect(find.text('Rp27.500'), findsOneWidget);
      expect(find.text('Bakso Jumbo'), findsOneWidget);
      expect(find.text('Rp20.000'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);

      await tester.tap(find.text('Simpan Transaksi'));
      expect(tapped, isTrue);

      await tester.enterText(find.byType(AppCurrencyField), '30000');
      await tester.pump();
      expect(lastAmount, 30000);
      expect(find.text('30.000'), findsOneWidget);
    },
  );
}
