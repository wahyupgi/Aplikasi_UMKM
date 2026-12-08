import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/exceptions/app_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../shared/providers/app_bootstrap_provider.dart';
import '../../../../shared/widgets/shared_widgets.dart';
import '../../domain/entities/settings_entities.dart';
import '../providers/settings_providers.dart';

/// Halaman Backup ZIP offline, Restore aman (validasi + auto-backup pengaman),
/// pengingat backup berkala, serta Reset Semua Data dengan konfirmasi berlapis.
class BackupRestorePage extends ConsumerStatefulWidget {
  const BackupRestorePage({super.key});

  @override
  ConsumerState<BackupRestorePage> createState() => _BackupRestorePageState();
}

class _BackupRestorePageState extends ConsumerState<BackupRestorePage> {
  bool _isWorking = false;
  BackupResult? _lastCreatedBackup;

  static const List<(int, String)> _reminderChoices = <(int, String)>[
    (0, 'Nonaktif'),
    (3, '3 Hari'),
    (7, '7 Hari'),
    (14, '14 Hari'),
    (30, '30 Hari'),
  ];

  Future<void> _createBackup() async {
    if (_isWorking) return;
    setState(() => _isWorking = true);
    try {
      final result = await ref
          .read(backupRestoreServiceProvider)
          .createBackupZip();
      ref.invalidate(appPreferencesProvider);
      if (!mounted) return;
      setState(() => _lastCreatedBackup = result);
      AppSnackbar.showSuccess(
        context,
        'Backup ZIP berhasil dibuat di penyimpanan lokal.',
      );
    } on AppException catch (e) {
      if (mounted) AppSnackbar.showError(context, e.message);
    } catch (e) {
      if (mounted) AppSnackbar.showError(context, 'Gagal membuat backup: $e');
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  Future<void> _pickAndRestoreBackup() async {
    if (_isWorking) return;
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const <String>['zip'],
      dialogTitle: 'Pilih File Backup UsahaFlow (.zip)',
    );
    final path = picked?.path;
    if (path == null || !mounted) return;

    final zipFile = File(path);
    setState(() => _isWorking = true);
    try {
      final service = ref.read(backupRestoreServiceProvider);
      final validation = await service.validateBackupZip(zipFile);
      if (!mounted) return;

      final createdDate = DateTime.tryParse(validation.createdAtIso)?.toLocal();
      final dateLabel = createdDate != null
          ? DateFormatter.formatDateTime(createdDate)
          : validation.createdAtIso;

      final confirmed = await showAppConfirmationDialog(
        context,
        title: 'Pulihkan Data dari Backup?',
        message:
            'Arsip valid (v${validation.appVersion}, skema v${validation.schemaVersion}, dibuat $dateLabel, ${validation.mediaCount} file media).\n\n'
            'Aplikasi akan otomatis membuat backup pengaman dari data saat ini sebelum menimpa database.',
        confirmLabel: 'Ya, Pulihkan Data',
      );
      if (!confirmed || !mounted) return;

      final restoreResult = await service.restoreFromBackupZip(zipFile);
      await invalidateAllAppDataProviders(ref);
      await ref.read(appBootstrapProvider.notifier).reload();
      if (!mounted) return;
      AppSnackbar.showSuccess(
        context,
        'Restore selesai (${restoreResult.mediaRestoredCount} media). Auto-backup pengaman tersimpan.',
      );
    } on AppException catch (e) {
      if (mounted) AppSnackbar.showError(context, e.message);
    } catch (e) {
      if (mounted) AppSnackbar.showError(context, 'Restore gagal: $e');
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  Future<void> _updateReminder(int days) async {
    try {
      await ref.read(settingsRepositoryProvider).updateBackupReminderDays(days);
      ref.invalidate(appPreferencesProvider);
      if (mounted) {
        AppSnackbar.showSuccess(
          context,
          days == 0
              ? 'Pengingat backup dinonaktifkan.'
              : 'Pengingat backup diatur setiap $days hari.',
        );
      }
    } catch (e) {
      if (mounted) AppSnackbar.showError(context, e.toString());
    }
  }

  Future<void> _startLayeredReset() async {
    if (_isWorking) return;

    final firstConfirm = await showAppConfirmationDialog(
      context,
      title: 'Reset Semua Data Aplikasi?',
      message: 'Langkah ini akan menghapus permanen seluruh transaksi, produk, bahan baku, stok, pengeluaran, modal, profil usaha, dan PIN lokal. Pastikan Anda sudah membuat backup ZIP terlebih dahulu.',
      confirmLabel: 'Lanjutkan',
      isDestructive: true,
    );
    if (!firstConfirm || !mounted) return;

    final typedConfirm = await _showTypedResetDialog();
    if (!typedConfirm || !mounted) return;

    setState(() => _isWorking = true);
    try {
      await ref.read(settingsRepositoryProvider).resetAllData(resetPin: true);
      await invalidateAllAppDataProviders(ref);
      await ref.read(appBootstrapProvider.notifier).reload();
      if (!mounted) return;
      AppSnackbar.showInfo(
        context,
        'Seluruh data telah direset. Silakan lakukan setup usaha baru.',
      );
    } catch (e) {
      if (mounted) AppSnackbar.showError(context, 'Reset gagal: $e');
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  Future<bool> _showTypedResetDialog() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => const _TypedResetConfirmDialog(),
    );
    return confirmed ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final prefsAsync = ref.watch(appPreferencesProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Backup, Restore & Reset')),
      body: prefsAsync.when(
        loading: () => const AppLoadingState(),
        error: (e, _) => AppErrorState(
          message: e.toString(),
          onRetry: () => ref.invalidate(appPreferencesProvider),
        ),
        data: (prefs) {
          final lastBackupLocal = prefs.lastBackupAt?.toLocal();
          final lastBackupLabel = lastBackupLocal != null
              ? DateFormatter.formatDateTime(lastBackupLocal)
              : 'Belum pernah backup';

          return ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              const AppStatusIndicator(
                label: 'Data UsahaFlow tersimpan 100% lokal di perangkat. Menghapus aplikasi (uninstall) akan menghapus database jika belum diekspor ke file backup.',
                tone: AppStatusTone.warning,
                icon: Icons.warning_amber_outlined,
              ),
              const SizedBox(height: 14),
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
                            'Status & Pengingat Backup',
                            style: theme.textTheme.titleMedium,
                          ),
                          AppStatusIndicator(
                            label: prefs.isBackupReminderDue
                                ? 'Perlu Backup'
                                : 'Terkendali',
                            tone: prefs.isBackupReminderDue
                                ? AppStatusTone.warning
                                : AppStatusTone.success,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Backup terakhir: $lastBackupLabel',
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Interval Pengingat Backup Lokal',
                        style: theme.textTheme.labelMedium,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: _reminderChoices.map((choice) {
                          return ChoiceChip(
                            label: Text(choice.$2),
                            selected: prefs.backupReminderDays == choice.$1,
                            onSelected: (_) => _updateReminder(choice.$1),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Backup Manual (.zip)',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Mengemas database SQLite (termasuk WAL checkpoint), foto produk, logo usaha, dan manifest verifikasi dalam 1 file ZIP.',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      AppPrimaryButton(
                        label: 'Buat Backup Sekarang (.zip)',
                        icon: Icons.archive_outlined,
                        isLoading: _isWorking,
                        onPressed: _createBackup,
                      ),
                      if (_lastCreatedBackup != null) ...<Widget>[
                        const SizedBox(height: 10),
                        Text(
                          'File: ${_lastCreatedBackup!.file.path}',
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 6),
                        AppSecondaryButton(
                          label: 'Bagikan / Simpan ke Folder Luar',
                          icon: Icons.share_outlined,
                          onPressed: () => ref
                              .read(backupRestoreServiceProvider)
                              .shareBackupFile(_lastCreatedBackup!.file),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Restore Data Aman',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Validasi checksum SHA-256, 21 tabel, serta PRAGMA integrity_check sebelum menimpa database. Backup pengaman dibuat otomatis.',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      AppSecondaryButton(
                        label: 'Pilih File Backup (.zip)',
                        icon: Icons.restore_outlined,
                        onPressed: _isWorking ? null : _pickAndRestoreBackup,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Zona Berbahaya',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: AppColors.error,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Reset data akan mengosongkan seluruh transaksi, produk, bahan baku, keuangan, profil usaha, dan PIN lokal secara permanen.',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.error,
                            side: const BorderSide(color: AppColors.error),
                            minimumSize: const Size(0, 48),
                          ),
                          icon: const Icon(Icons.delete_forever_outlined),
                          label: const Text('Reset Semua Data Aplikasi'),
                          onPressed: _isWorking ? null : _startLayeredReset,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TypedResetConfirmDialog extends StatefulWidget {
  const _TypedResetConfirmDialog();

  @override
  State<_TypedResetConfirmDialog> createState() =>
      _TypedResetConfirmDialogState();
}

class _TypedResetConfirmDialogState extends State<_TypedResetConfirmDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canConfirm = _ctrl.text.trim().toUpperCase() == 'RESET DATA';
    return AlertDialog(
      title: const Text('Konfirmasi Terakhir'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'Ketik RESET DATA untuk menghapus seluruh data lokal secara permanen:',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _ctrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Ketik RESET DATA',
                hintText: 'RESET DATA',
              ),
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.error),
          onPressed: canConfirm ? () => Navigator.of(context).pop(true) : null,
          child: const Text('Hapus Permanen'),
        ),
      ],
    );
  }
}
