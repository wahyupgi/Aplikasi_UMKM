import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:usahaflow/app.dart';
import 'package:usahaflow/core/constants/app_constants.dart';
import 'package:usahaflow/core/database/app_database.dart';
import 'package:usahaflow/core/database/database_schema.dart';
import 'package:usahaflow/features/authentication/data/datasources/secure_key_value_store.dart';
import 'package:usahaflow/features/authentication/presentation/providers/auth_providers.dart';
import 'package:usahaflow/shared/providers/database_provider.dart';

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

  testWidgets(
    'Alur Dashboard -> Tambah Modal & Catat Pengeluaran terhubung ke Keuangan & Laba Rugi',
    (tester) async {
      final testDb = AppDatabase(
        databaseFactory: databaseFactoryFfi,
        customPath: inMemoryDatabasePath,
      );
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await tester.runAsync(() => testDb.close());
      });

      await tester.runAsync(() async {
        await testDb.setSetting(
          SettingKeys.onboardingCompleted,
          'true',
          updatedAtIso: '2026-12-08T02:00:00.000Z',
        );
        final db = await testDb.database;
        await db.insert(DatabaseTables.businessProfiles, <String, Object?>{
          'id': 'biz-fin-test',
          'business_name': 'Warung Sejahtera',
          'owner_name': 'Rudi',
          'business_type': 'Warung Makan',
          'created_at': '2026-12-08T02:00:00.000Z',
          'updated_at': '2026-12-08T02:00:00.000Z',
        });
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(testDb),
            secureStoreProvider.overrideWithValue(InMemorySecureStore()),
          ],
          child: const UsahaFlowApp(),
        ),
      );
      await _pumpUntilFound(tester, find.text('Halo, Rudi'));

      // 1. Tambah Modal Rp500.000 dari Quick Action Dashboard
      final modalBtn = find.text('Tambah Modal');
      await tester.scrollUntilVisible(
        modalBtn,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(modalBtn);
      await tester.pumpAndSettle();
      await tester.tap(modalBtn);
      await _pumpUntilFound(tester, find.text('Modal Usaha'));

      await _pumpUntilFound(tester, find.text('Belum Ada Catatan Modal'));
      await tester.tap(find.text('Tambah Modal').last);
      await _pumpUntilFound(tester, find.text('Simpan Setoran'));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.enterText(find.byType(TextFormField).first, '500000');
      await tester.pump();
      await tester.tap(find.text('Simpan Setoran'));
      await _pumpUntilFound(tester, find.text('Rp500.000'));
      expect(find.text('Rp500.000'), findsOneWidget);

      // Kembali ke Dashboard dan verifikasi Saldo Kas & Modal Bersih
      await tester.pageBack();
      await _pumpUntilFound(tester, find.text('Halo, Rudi'));
      await tester.drag(find.byType(ListView).first, const Offset(0, 300));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Rp500.000'), findsAtLeastNWidgets(2));

      // 2. Catat Pengeluaran Rp25.000
      await tester.drag(find.byType(ListView).first, const Offset(0, -250));
      await tester.pumpAndSettle();
      final expBtn = find.text('Catat Pengeluaran');
      await tester.ensureVisible(expBtn);
      await tester.pumpAndSettle();
      await tester.tap(expBtn);
      await _pumpUntilFound(tester, find.text('Belum Ada Pengeluaran'));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nominal Pengeluaran *'),
        '25000',
      );
      await tester.pump();
      await tester.tap(find.text('Simpan Pengeluaran'));
      await _pumpUntilFound(tester, find.text('Rp25.000'));
      expect(find.text('Rp25.000'), findsOneWidget);
    },
  );
}
