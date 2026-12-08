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
import 'package:usahaflow/features/authentication/data/datasources/secure_key_value_store.dart';
import 'package:usahaflow/features/authentication/presentation/providers/auth_providers.dart';
import 'package:usahaflow/features/settings/presentation/pages/edit_business_profile_page.dart';
import 'package:usahaflow/features/settings/presentation/pages/tax_settings_page.dart';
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

Future<void> _pumpUntilGone(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 10),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 50));
    if (finder.evaluate().isEmpty) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
  }
}

Finder _pageScrollable() {
  return find
      .byWidgetPredicate(
        (w) =>
            w is Scrollable &&
            w.axisDirection == AxisDirection.down &&
            w.restorationId != 'editable',
      )
      .last;
}

Future<void> _settleAndCloseDb(WidgetTester tester, AppDatabase testDb) async {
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

Future<AppDatabase> _seedSettingsFixture(WidgetTester tester) async {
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
      'id': 'biz-p7-1',
      'business_name': 'Bakso Awal',
      'owner_name': 'Rama',
      'business_type': 'Bakso',
      'created_at': '2026-12-08T02:00:00.000Z',
      'updated_at': '2026-12-08T02:00:00.000Z',
    });
  });
  return testDb;
}

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    await initializeDateFormatting('id_ID', null);
  });

  testWidgets(
    'Profil -> Edit Profil Usaha & Pengaturan Pajak menyimpan perubahan',
    (tester) async {
      final testDb = await _seedSettingsFixture(tester);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(testDb),
            secureStoreProvider.overrideWithValue(InMemorySecureStore()),
          ],
          child: const UsahaFlowApp(),
        ),
      );
      await _pumpUntilFound(tester, find.text('Halo, Rama'));
      await tester.pumpAndSettle();

      await tester.tap(find.text(AppStrings.navProfile));
      await _pumpUntilFound(tester, find.text('Bakso Awal'));

      // 1. Edit Profil Usaha
      await tester.tap(find.byTooltip('Edit Profil Usaha'));
      await _pumpUntilFound(tester, find.text('Edit Profil Usaha'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nama Usaha *'),
        'Bakso Jaya Baru',
      );
      final saveProfileBtn = find.text('Simpan Perubahan Profil');
      await tester.scrollUntilVisible(
        saveProfileBtn,
        200,
        scrollable: _pageScrollable(),
      );
      await tester.ensureVisible(saveProfileBtn);
      await tester.pumpAndSettle();
      await tester.tap(saveProfileBtn);
      await _pumpUntilGone(tester, find.byType(EditBusinessProfilePage));
      await _pumpUntilGone(tester, find.byType(CircularProgressIndicator));
      await _pumpUntilFound(tester, find.text('Bakso Jaya Baru'));
      expect(find.byType(EditBusinessProfilePage), findsNothing);
      expect(find.text('Bakso Jaya Baru'), findsOneWidget);

      // 2. Pengaturan Pajak -> ubah menjadi PB1 5%
      await tester.tap(find.text('Pengaturan Pajak'));
      await _pumpUntilFound(tester, find.text('Simulasi Perhitungan Struk'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Label Pajak *'),
        'PB1',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Tarif Pajak (%) *'),
        '5',
      );
      await tester.pump();
      expect(find.text('Rp105.000'), findsOneWidget);

      final saveTaxBtn = find.text('Simpan Pengaturan Pajak');
      await tester.scrollUntilVisible(
        saveTaxBtn,
        200,
        scrollable: _pageScrollable(),
      );
      await tester.ensureVisible(saveTaxBtn);
      await tester.pumpAndSettle();
      await tester.tap(saveTaxBtn);
      await _pumpUntilGone(tester, find.byType(TaxSettingsPage));
      await _pumpUntilGone(tester, find.byType(CircularProgressIndicator));
      await _pumpUntilFound(tester, find.text('PB1 aktif (5%)'));
      expect(find.byType(TaxSettingsPage), findsNothing);
      expect(find.text('PB1 aktif (5%)'), findsOneWidget);

      await _settleAndCloseDb(tester, testDb);
    },
  );

  testWidgets(
    'Backup, Restore & Reset Data menampilkan peringatan uninstall dan reset berlapis mengarahkan ke Onboarding',
    (tester) async {
      final testDb = await _seedSettingsFixture(tester);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(testDb),
            secureStoreProvider.overrideWithValue(InMemorySecureStore()),
          ],
          child: const UsahaFlowApp(),
        ),
      );
      await _pumpUntilFound(tester, find.text('Halo, Rama'));
      await tester.pumpAndSettle();

      await tester.tap(find.text(AppStrings.navProfile));
      await _pumpUntilFound(tester, find.text('Backup, Restore & Reset Data'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Backup, Restore & Reset Data'));
      await _pumpUntilFound(tester, find.text('Status & Pengingat Backup'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Menghapus aplikasi (uninstall)'),
        findsOneWidget,
      );

      // Ubah interval pengingat backup ke 3 Hari
      await tester.tap(find.text('3 Hari'));
      await _pumpUntilFound(
        tester,
        find.text('Pengingat backup diatur setiap 3 hari.'),
      );

      // Reset Berlapis
      final resetBtn = find.text('Reset Semua Data Aplikasi');
      await tester.scrollUntilVisible(
        resetBtn,
        250,
        scrollable: _pageScrollable(),
      );
      ScaffoldMessenger.of(tester.element(resetBtn)).clearSnackBars();
      await tester.pumpAndSettle();
      await tester.ensureVisible(resetBtn);
      await tester.tap(resetBtn);
      await tester.pumpAndSettle();

      // Dialog konfirmasi pertama
      await tester.tap(find.text('Lanjutkan'));
      await tester.pumpAndSettle();

      // Dialog kedua: tombol Hapus Permanen nonaktif sebelum mengetik RESET DATA
      final confirmDeleteBtn = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Hapus Permanen'),
      );
      expect(confirmDeleteBtn.onPressed, isNull);

      await tester.enterText(
        find.widgetWithText(TextField, 'Ketik RESET DATA'),
        'RESET DATA',
      );
      await tester.pump();
      await tester.tap(find.text('Hapus Permanen'));
      await _pumpUntilFound(tester, find.text('Siapkan Usaha Anda'));
      await tester.pumpAndSettle();

      expect(find.text('Siapkan Usaha Anda'), findsOneWidget);

      await _settleAndCloseDb(tester, testDb);
    },
  );
}
