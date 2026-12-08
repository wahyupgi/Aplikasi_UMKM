import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/constants/route_paths.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../shared/providers/app_bootstrap_provider.dart';
import '../../../../shared/providers/database_provider.dart';
import '../../../../shared/providers/theme_provider.dart';
import '../../../../shared/widgets/shared_widgets.dart';
import '../../../cashier/presentation/providers/cashier_providers.dart';
import '../../../onboarding/presentation/providers/onboarding_providers.dart';
import '../../../products/presentation/providers/product_providers.dart';
import '../providers/settings_providers.dart';

/// Halaman Profil & Pengaturan Aplikasi.
class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  Future<void> _loadDemoData(BuildContext context, WidgetRef ref) async {
    final confirmed = await showAppConfirmationDialog(
      context,
      title: 'Muat 6 Produk Contoh?',
      message: 'Produk contoh (Bakso Jumbo, Bakso Biasa, Mie Ayam, Es Teh, Es Jeruk, Air Mineral) akan ditambahkan ke daftar produk.',
      confirmLabel: 'Muat Contoh',
    );
    if (!confirmed || !context.mounted) return;

    await ref.read(productRepositoryProvider).loadDemoProducts();
    ref.invalidate(productsProvider);
    ref.invalidate(cashierProductsProvider);
    ref.invalidate(categoriesProvider);
    ref.invalidate(demoDataLoadedProvider);
    ref.invalidate(appSettingProvider(SettingKeys.demoDataLoaded));
    if (context.mounted) {
      AppSnackbar.showSuccess(context, 'Data contoh produk berhasil dimuat.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final dbHealthAsync = ref.watch(databaseHealthProvider);
    final profileAsync = ref.watch(businessProfileProvider);
    final prefsAsync = ref.watch(appPreferencesProvider);
    final bootstrap = ref.watch(appBootstrapProvider);
    final demoLoadedAsync = ref.watch(demoDataLoadedProvider);
    final demoLoaded = demoLoadedAsync.value ?? false;
    final prefs = prefsAsync.value;

    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.navProfile)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          // Profil Usaha
          profileAsync.when(
            loading: () => const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: AppLoadingState(message: 'Memuat profil usaha...'),
              ),
            ),
            error: (e, _) => Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: AppErrorState(
                  message: e.toString(),
                  onRetry: () => ref.invalidate(businessProfileProvider),
                ),
              ),
            ),
            data: (profile) => Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: <Widget>[
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: Theme.of(context).colorScheme.primary
                          .withValues(alpha: 0.12),
                      backgroundImage: profile?.logoPath != null
                          ? FileImage(File(profile!.logoPath!))
                          : null,
                      child: profile?.logoPath == null
                          ? Icon(
                              Icons.storefront_outlined,
                              color: Theme.of(context).colorScheme.primary,
                            )
                          : null,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            profile?.businessName ?? AppConstants.appName,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            profile != null
                                ? '${profile.ownerName} • ${profile.businessType}'
                                : 'Profil usaha belum diatur',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          if (profile?.address != null ||
                              profile?.phone != null) ...<Widget>[
                            const SizedBox(height: 4),
                            Text(
                              <String?>[
                                profile?.address,
                                profile?.phone,
                              ].whereType<String>().join(' • '),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Edit Profil Usaha',
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => context.push(RoutePaths.editProfile),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Pengaturan Pajak & Backup
          Card(
            child: Column(
              children: <Widget>[
                if (prefs != null && prefs.isBackupReminderDue)
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 14, 16, 4),
                    child: AppStatusIndicator(
                      label: 'Pengingat Backup: data belum dicadangkan sesuai jadwal.',
                      tone: AppStatusTone.warning,
                      icon: Icons.backup_outlined,
                    ),
                  ),
                ListTile(
                  leading: const Icon(Icons.receipt_outlined),
                  title: const Text('Pengaturan Pajak'),
                  subtitle: Text(
                    prefs == null
                        ? 'Memuat konfigurasi pajak...'
                        : prefs.taxEnabled
                        ? '${prefs.taxLabel} aktif (${prefs.taxRatePercent == prefs.taxRatePercent.roundToDouble() ? prefs.taxRatePercent.round() : prefs.taxRatePercent.toStringAsFixed(1)}%)'
                        : 'Pajak transaksi nonaktif',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push(RoutePaths.taxSettings),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.backup_outlined),
                  title: const Text('Backup, Restore & Reset Data'),
                  subtitle: Text(
                    prefs?.lastBackupAt != null
                        ? 'Backup terakhir: ${DateFormatter.formatShortDate(prefs!.lastBackupAt!.toLocal())}'
                        : 'Belum pernah backup ZIP lokal',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push(RoutePaths.backupRestore),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Keamanan PIN Lokal
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        'Keamanan PIN Lokal',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      AppStatusIndicator(
                        label: bootstrap.pinEnabled ? 'Aktif' : 'Nonaktif',
                        tone: bootstrap.pinEnabled
                            ? AppStatusTone.success
                            : AppStatusTone.neutral,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Lindungi akses aplikasi menggunakan PIN 6 digit yang disimpan terenkripsi di perangkat.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  AppSecondaryButton(
                    label: bootstrap.pinEnabled
                        ? 'Kelola / Ubah PIN'
                        : 'Aktifkan PIN 6 Digit',
                    icon: Icons.lock_outline,
                    onPressed: () => context.push(RoutePaths.pinSettings),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Data Contoh Opsional
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        'Data Contoh Produk',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      AppStatusIndicator(
                        label: demoLoaded ? 'Dimuat' : 'Belum Dimuat',
                        tone: demoLoaded
                            ? AppStatusTone.info
                            : AppStatusTone.neutral,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Memuat 6 produk contoh (Bakso Jumbo, Bakso Biasa, Mie Ayam, Es Teh, Es Jeruk, Air Mineral) untuk uji coba.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  AppSecondaryButton(
                    label: demoLoaded
                        ? 'Data Contoh Sudah Dimuat'
                        : 'Muat 6 Produk Contoh',
                    icon: Icons.auto_awesome_outlined,
                    onPressed: demoLoaded
                        ? null
                        : () => _loadDemoData(context, ref),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Tampilan Tema
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Tampilan Aplikasi',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Pilihan tema tersimpan otomatis di database lokal.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<ThemeMode>(
                    segments: const <ButtonSegment<ThemeMode>>[
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.system,
                        label: Text('Sistem'),
                        icon: Icon(Icons.brightness_auto_outlined),
                      ),
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.light,
                        label: Text('Terang'),
                        icon: Icon(Icons.light_mode_outlined),
                      ),
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.dark,
                        label: Text('Gelap'),
                        icon: Icon(Icons.dark_mode_outlined),
                      ),
                    ],
                    selected: <ThemeMode>{themeMode},
                    onSelectionChanged: (selection) async {
                      await ref
                          .read(themeModeProvider.notifier)
                          .setThemeMode(selection.first);
                      if (context.mounted) {
                        AppSnackbar.showSuccess(
                          context,
                          'Tema aplikasi diperbarui.',
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Status Database Lokal
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: dbHealthAsync.when(
                loading: () => const AppLoadingState(
                  message: 'Memeriksa integritas SQLite...',
                ),
                error: (error, _) => AppErrorState(
                  message: error.toString(),
                  onRetry: () => ref.invalidate(databaseHealthProvider),
                ),
                data: (status) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Text(
                          'Status Database Lokal',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        AppStatusIndicator(
                          label: status.isHealthy ? 'Sehat' : 'Perlu Periksa',
                          tone: status.isHealthy
                              ? AppStatusTone.success
                              : AppStatusTone.error,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _InfoRow(
                      label: 'Aplikasi',
                      value:
                          '${AppConstants.appName} v${AppConstants.appVersion}',
                    ),
                    const SizedBox(height: 6),
                    _InfoRow(
                      label: 'Versi Skema SQLite',
                      value: 'v${status.schemaVersion}',
                    ),
                    const SizedBox(height: 6),
                    _InfoRow(
                      label: 'Jumlah Tabel Aktif',
                      value: '${status.tableCount} tabel',
                    ),
                    const SizedBox(height: 12),
                    AppSecondaryButton(
                      label: 'Periksa Ulang Integritas',
                      icon: Icons.verified_outlined,
                      onPressed: () => ref.invalidate(databaseHealthProvider),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          const AppStatusIndicator(
            label: 'Catatan: seluruh data disimpan lokal. Selalu buat backup ZIP sebelum mencopot pemasangan aplikasi.',
            tone: AppStatusTone.info,
            icon: Icons.info_outline,
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Text(label, style: theme.textTheme.bodySmall),
        Text(
          value,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
