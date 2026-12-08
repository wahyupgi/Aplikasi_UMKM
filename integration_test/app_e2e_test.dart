import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:usahaflow/app.dart';
import 'package:usahaflow/core/constants/app_strings.dart';
import 'package:usahaflow/core/database/app_database.dart';
import 'package:usahaflow/features/authentication/data/datasources/secure_key_value_store.dart';
import 'package:usahaflow/features/authentication/presentation/providers/auth_providers.dart';
import 'package:usahaflow/shared/providers/database_provider.dart';

Future<void> _pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 15),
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
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'End-to-end Android offline flow: Onboarding -> Kasir -> Struk -> Dashboard -> Laporan -> Profil',
    (tester) async {
      await initializeDateFormatting('id_ID', null);
      final tempDir = await Directory.systemTemp.createTemp('uf_e2e_');
      final testDb = AppDatabase(
        customPath: p.join(tempDir.path, 'usahaflow_e2e.db'),
      );
      final secureStore = InMemorySecureStore();

      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await testDb.close();
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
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
      await _pumpUntilFound(tester, find.text('Siapkan Usaha Anda'));

      // 1. Onboarding dengan data contoh
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nama Usaha *'),
        'Warung Bakso E2E',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nama Pemilik *'),
        'Bagus',
      );
      final demoSwitch = find.text('Muat 6 Produk Contoh');
      await tester.scrollUntilVisible(demoSwitch, 200);
      await tester.tap(demoSwitch);
      await tester.pumpAndSettle();

      final submitBtn = find.text('Mulai Gunakan UsahaFlow');
      await tester.scrollUntilVisible(submitBtn, 200);
      await tester.tap(submitBtn);
      await _pumpUntilFound(tester, find.text('Halo, Bagus'));
      await tester.pumpAndSettle();

      // 2. Kasir -> Checkout Cash Bakso Jumbo
      await tester.tap(find.text(AppStrings.navCashier));
      await _pumpUntilFound(tester, find.text('Bakso Jumbo'));
      await tester.tap(find.text('Bakso Jumbo'));
      await tester.pump();
      await tester.tap(find.text('Checkout'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Bayar Tunai (Cash)'));
      await tester.tap(find.text('Bayar Tunai (Cash)'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).last, '25000');
      await tester.pump();

      await tester.ensureVisible(find.text('Selesaikan Pembayaran'));
      await tester.tap(find.text('Selesaikan Pembayaran'));
      await _pumpUntilFound(tester, find.text('WARUNG BAKSO E2E'));
      expect(find.textContaining('HPP'), findsNothing);

      // 3. Kembali & cek Dashboard
      await tester.pageBack();
      await _pumpUntilFound(tester, find.text(AppStrings.navHome));
      await tester.tap(find.text(AppStrings.navHome));
      await _pumpUntilFound(tester, find.text('Rp20.000'));

      // 4. Cek Laporan
      await tester.tap(find.text(AppStrings.navReports));
      await _pumpUntilFound(tester, find.text('Omzet Periode'));
      expect(find.text('Rp20.000'), findsWidgets);

      // 5. Cek Profil & status 21 tabel
      await tester.tap(find.text(AppStrings.navProfile));
      await _pumpUntilFound(tester, find.text('Status Database Lokal'));
      await tester.scrollUntilVisible(find.text('21 tabel'), 200);
      expect(find.text('21 tabel'), findsOneWidget);
    },
  );
}
