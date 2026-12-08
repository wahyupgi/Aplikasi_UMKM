/// Konstanta inti aplikasi UsahaFlow.
abstract final class AppConstants {
  static const String appName = 'UsahaFlow';
  static const String appSubtitle = 'Kasir & Keuangan UMKM Offline';
  static const String appVersion = '1.0.0';

  static const String databaseName = 'usahaflow.db';
  static const int databaseVersion = 1;

  /// Skala fixed-point untuk kuantitas pecahan dan biaya satuan (1.000 = 1000).
  static const int fixedPointScale = 1000;

  /// Skala basis points pajak (1% = 100 bps, 10% = 1000 bps).
  static const int basisPointsScale = 10000;
  static const int defaultTaxRateBps = 1000; // 10%
  static const String defaultTaxLabel = 'Pajak';

  static const int pinLength = 6;
  static const int maxPinAttempts = 5;
  static const int defaultBackupReminderDays = 7;

  // Mode transaksi
  static const String modeReal = 'REAL';
  static const String modeDemo = 'DEMO';

  // Mode stok produk
  static const String stockModeNone = 'NONE';
  static const String stockModeDirect = 'DIRECT';
  static const String stockModeRecipe = 'RECIPE';

  // Metode perhitungan HPP
  static const String hppMethodManual = 'MANUAL';
  static const String hppMethodRecipe = 'RECIPE';

  // Metode pembayaran
  static const String paymentMethodCash = 'CASH';
  static const String paymentMethodQrisSimulation = 'QRIS_SIMULATION';

  // Status pembayaran & transaksi
  static const String statusPending = 'PENDING';
  static const String statusPaid = 'PAID';
  static const String statusSuccess = 'SUCCESS';
  static const String statusCancelled = 'CANCELLED';
  static const String statusVoided = 'VOIDED';
  static const String statusReturned = 'RETURNED';
}

/// Kunci pengaturan yang tersimpan di tabel `app_settings`.
abstract final class SettingKeys {
  static const String onboardingCompleted = 'onboarding_completed';
  static const String taxEnabled = 'tax_enabled';
  static const String taxRateBps = 'tax_rate_bps';
  static const String taxLabel = 'tax_label';
  static const String themeMode = 'theme_mode';
  static const String pinEnabled = 'pin_enabled';
  static const String transactionMode = 'transaction_mode';
  static const String demoDataLoaded = 'demo_data_loaded';
  static const String lastBackupAt = 'last_backup_at';
  static const String backupReminderDays = 'backup_reminder_days';
}
