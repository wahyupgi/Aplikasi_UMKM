import 'dart:io';

/// Preferensi aplikasi lokal yang tersimpan di `app_settings`.
class AppPreferences {
  const AppPreferences({
    required this.taxEnabled,
    required this.taxLabel,
    required this.taxRateBps,
    required this.backupReminderDays,
    this.lastBackupAtIso,
  });

  final bool taxEnabled;
  final String taxLabel;
  final int taxRateBps;
  final int backupReminderDays;
  final String? lastBackupAtIso;

  double get taxRatePercent => taxRateBps / 100.0;

  DateTime? get lastBackupAt =>
      lastBackupAtIso == null ? null : DateTime.tryParse(lastBackupAtIso!);

  /// Mengembalikan `true` jika pengingat backup aktif dan sudah melewati interval.
  bool get isBackupReminderDue {
    if (backupReminderDays <= 0) return false;
    final last = lastBackupAt;
    if (last == null) return true;
    final diffDays = DateTime.now().toUtc().difference(last.toUtc()).inDays;
    return diffDays >= backupReminderDays;
  }
}

/// Hasil pembuatan paket backup ZIP offline.
class BackupResult {
  const BackupResult({
    required this.file,
    required this.createdAtIso,
    required this.dbSizeBytes,
    required this.mediaCount,
    required this.sha256,
  });

  final File file;
  final String createdAtIso;
  final int dbSizeBytes;
  final int mediaCount;
  final String sha256;
}

/// Hasil validasi isi arsip backup ZIP sebelum proses restore.
class BackupValidationResult {
  const BackupValidationResult({
    required this.appVersion,
    required this.schemaVersion,
    required this.createdAtIso,
    required this.mediaCount,
    required this.dbSizeBytes,
  });

  final String appVersion;
  final int schemaVersion;
  final String createdAtIso;
  final int mediaCount;
  final int dbSizeBytes;
}

/// Hasil pemulihan data dari arsip backup ZIP.
class RestoreResult {
  const RestoreResult({
    required this.safetyBackupFile,
    required this.restoredSchemaVersion,
    required this.mediaRestoredCount,
  });

  final File safetyBackupFile;
  final int restoredSchemaVersion;
  final int mediaRestoredCount;
}
