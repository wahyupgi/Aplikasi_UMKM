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

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    await initializeDateFormatting('id_ID', null);
  });

  testWidgets(
    'Alur Dashboard -> Tambah Bahan Baku -> Pembelian -> Resep & HPP Otomatis',
    (tester) async {
      final testDb = AppDatabase(
        databaseFactory: databaseFactoryFfi,
        customPath: inMemoryDatabasePath,
      );
      addTearDown(() async {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pump();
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
          'id': 'biz-inv-test',
          'business_name': 'Bakso Mantap',
          'owner_name': 'Eko',
          'business_type': 'Bakso',
          'created_at': '2026-12-08T02:00:00.000Z',
          'updated_at': '2026-12-08T02:00:00.000Z',
        });
        await DatabaseSeeder.seedDemoData(db);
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
      await _pumpUntilFound(tester, find.text('Halo, Eko'));

      // 1. Buka Bahan Baku & Stok dari Dashboard
      final invBtn = find.text('Bahan Baku & Stok');
      await tester.scrollUntilVisible(
        invBtn,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(invBtn);
      await tester.pumpAndSettle();
      await tester.tap(invBtn);
      await _pumpUntilFound(tester, find.text('Belum Ada Bahan Baku'));
      await tester.pumpAndSettle();

      // 2. Tambah bahan baku Daging Sapi (satuan dasar g)
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nama Bahan Baku *'),
        'Daging Sapi',
      );
      final saveIngredientBtn = find.text('Simpan Bahan');
      await tester.ensureVisible(saveIngredientBtn);
      await tester.pumpAndSettle();
      await tester.tap(saveIngredientBtn);
      await _pumpUntilGone(tester, saveIngredientBtn);
      await _pumpUntilFound(tester, find.textContaining('Stok: 0 g'));
      await tester.pumpAndSettle();
      expect(find.text('Daging Sapi'), findsOneWidget);

      // 3. Catat pembelian 1 kg = Rp100.000 (menjadi 1000 g @ Rp100/g)
      await tester.tap(find.byTooltip('Pembelian Bahan Baku'));
      await _pumpUntilFound(tester, find.text('Pembelian Bahan Baku'));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Jumlah Beli *'),
        '1000',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Total Harga Beli *'),
        '100000',
      );
      await tester.pump();

      final savePurchaseBtn = find.text('Simpan Pembelian');
      await tester.scrollUntilVisible(
        savePurchaseBtn,
        200,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .last,
      );
      await tester.ensureVisible(savePurchaseBtn);
      await tester.pumpAndSettle();
      await tester.tap(savePurchaseBtn);
      await _pumpUntilFound(tester, find.textContaining('Stok: 1000 g'));
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.textContaining('Stok: 1000 g'), findsOneWidget);

      // 4. Kembali ke Dashboard lalu buka Produk -> Atur Resep & HPP pada Bakso Jumbo
      await tester.pageBack();
      await _pumpUntilFound(tester, find.text(AppStrings.navProducts));
      await tester.tap(find.text(AppStrings.navProducts));
      await _pumpUntilFound(tester, find.text('Bakso Jumbo'));
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );

      // Filter ke Bakso Jumbo agar berada paling atas (tidak tertutup FAB)
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Cari produk'),
        'Bakso Jumbo',
      );
      await _pumpUntilGone(tester, find.text('Air Mineral'));
      await _pumpUntilFound(tester, find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(PopupMenuButton<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Atur Resep & HPP'));
      await _pumpUntilFound(tester, find.text('Tambah Bahan ke Resep'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tambah Bahan ke Resep'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Takaran per porsi'),
        '120',
      );
      await tester.pump();
      expect(find.text('Estimasi biaya bahan: Rp12.000'), findsOneWidget);

      final saveRecipeBtn = find.text('Simpan Resep');
      ScaffoldMessenger.of(tester.element(saveRecipeBtn)).clearSnackBars();
      await tester.pumpAndSettle();
      await tester.ensureVisible(saveRecipeBtn);
      await tester.pumpAndSettle();
      await tester.tap(saveRecipeBtn);
      await _pumpUntilGone(tester, saveRecipeBtn);
      await _pumpUntilFound(tester, find.text('HPP Rp12.000'));
      await tester.pumpAndSettle();
      expect(saveRecipeBtn, findsNothing);
      expect(find.text('HPP Rp12.000'), findsOneWidget);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
    },
  );
}
