# UsahaFlow — Aplikasi Kasir (POS) & Manajemen Keuangan UMKM Offline

**UsahaFlow** adalah aplikasi mobile Android berbasis **Flutter** dan **SQLite** untuk membantu pelaku UMKM perorangan (warung bakso, mie ayam, warung makan, kedai kopi, dll.) mencatat penjualan kasir, stok bahan baku & resep HPP otomatis, modal, pengeluaran, arus kas, dan laporan laba rugi **100% tanpa koneksi internet**.

---

## Fitur Utama

1. **100% Offline & Privasi Penuh**
   - Seluruh data tersimpan lokal di SQLite perangkat (`usahaflow.db` dengan mode WAL & `PRAGMA foreign_keys = ON`) tanpa backend, REST API, cloud database, atau registrasi akun online.
   - Tidak memerlukan izin `INTERNET` pada `AndroidManifest.xml`.
2. **Onboarding & Keamanan PIN Lokal**
   - Setup profil usaha, modal awal, pengaturan pajak fleksibel, opsi muat 6 produk contoh, serta PIN keamanan 6 digit opsional.
   - PIN di-hash menggunakan **SHA-256 + random salt** (10.000 iterasi), disimpan di `flutter_secure_storage`, dan dilindungi pembatasan 5 percobaan dengan cooldown bertingkat.
3. **Manajemen Produk, Bahan Baku, Resep & HPP Otomatis**
   - CRUD kategori & produk (foto lokal terkompresi, harga jual, HPP manual atau otomatis berbasis resep, mode stok `NONE`, `DIRECT`, `RECIPE`).
   - Master bahan baku & supplier opsional dengan konversi satuan (`kg`/`g`, `l`/`ml`, `pcs`, `porsi`) dan perhitungan *Weighted Average Cost* (WAC).
   - Produk yang pernah memiliki riwayat transaksi dilindungi dari penghapusan permanen; snapshot harga & HPP historis tetap utuh.
4. **Kasir (POS), Pembayaran Cash & QRIS Simulasi, Struk Digital**
   - Grid produk cepat, pencarian, filter kategori, catatan pesanan, nama pelanggan & nomor meja opsional, diskon nominal/persentase, serta pajak yang dapat dikonfigurasi.
   - Checkout atomik dengan `idempotency_key` untuk mencegah transaksi ganda.
   - Pembayaran **Tunai (Cash)** dan **QRIS Simulasi** (`qr_flutter` lokal dengan UUID + nonce). Transaksi simulasi memiliki `is_simulation = 1` dan terpisah penuh dari laporan aktual maupun stok aktual.
   - Pratinjau struk digital (tanpa menampilkan HPP/laba kepada pelanggan), watermark simulasi, cetak/ekspor PDF, dan bagikan.
   - Riwayat transaksi dengan filter, pagination, detail transaksi, dan void/retur anti-duplikat.
5. **Manajemen Keuangan & Akuntansi UMKM Akurat**
   - Pemisahan tegas antara **Modal** (`INITIAL`, `DEPOSIT`, `WITHDRAWAL`), **Saldo Kas**, **Omzet**, **Penjualan Bersih**, **HPP**, **Laba Kotor**, **Laba Bersih**, **Pendapatan Lain**, **Pengeluaran** (9 kategori bawaan + custom), **Pembelian Bahan Baku**, dan **Pajak Pungutan** (tidak masuk omzet/laba).
6. **Dashboard Aktual & Laporan Analitik + Ekspor**
   - Dashboard membaca langsung SQLite: Saldo Kas, Modal Disetor/Bersih, Omzet Hari Ini, Laba Bersih Hari Ini, HPP Terjual, Laba Kotor, Pengeluaran, Peringatan Stok Menipis, Grafik Penjualan 7 Hari Terakhir (`fl_chart`), Produk Terlaris, dan Transaksi Terakhir.
   - Laporan 5 tab (`Ringkasan`, `Laba Rugi`, `Penjualan`, `Keuangan`, `Stok`) dengan filter mode `Aktual`/`Simulasi` dan periode (`Hari Ini`, `7 Hari`, `Bulan Ini`, `Tahun Ini`, `Custom`) serta ekspor ke **PDF**, **Excel (`.xlsx`)**, dan **CSV**.
7. **Pengaturan, Backup ZIP, Restore Aman & Reset Berlapis**
   - Edit profil & logo usaha, pengaturan pajak, tema Terang/Gelap/Sistem, pengingat backup berkala, backup manual ZIP (WAL checkpoint + media + `manifest.json` ber-SHA-256), restore aman dengan validasi integritas + *auto-backup* pengaman, serta reset data dengan konfirmasi ketik `RESET DATA`.

---

## Teknologi

- **Framework & Bahasa**: Flutter (Material Design 3) & Dart
- **Database**: SQLite (`sqflite` + `sqflite_common_ffi` untuk pengujian)
- **State Management & Routing**: Riverpod (`flutter_riverpod`) & GoRouter (`go_router`)
- **Paket Pendukung**: `intl`, `uuid`, `crypto`, `flutter_secure_storage`, `qr_flutter`, `fl_chart`, `pdf`, `printing`, `excel`, `file_picker`, `archive`, `image_picker`, `path_provider`, `share_plus`

---

## Struktur Project

```text
usahaflow/
├── android/
├── assets/
│   ├── images/
│   └── icons/
├── lib/
│   ├── main.dart
│   ├── app.dart
│   ├── core/
│   │   ├── constants/
│   │   ├── database/
│   │   ├── exceptions/
│   │   ├── routes/
│   │   ├── services/
│   │   ├── theme/
│   │   └── utils/
│   ├── features/
│   │   ├── onboarding/
│   │   ├── authentication/
│   │   ├── dashboard/
│   │   ├── cashier/
│   │   ├── products/
│   │   ├── inventory/
│   │   ├── finance/
│   │   ├── payments/
│   │   ├── transactions/
│   │   ├── reports/
│   │   └── settings/
│   └── shared/
│       ├── providers/
│       └── widgets/
├── test/
├── integration_test/
│   └── app_e2e_test.dart
├── IMPLEMENTATION_PLAN.md
├── DATABASE_SCHEMA.md
├── TASKS.md
└── pubspec.yaml
```

---

## Menjalankan, Menguji & Build APK

```bash
# 1. Mengunduh dependency
flutter pub get

# 2. Format kode
dart format .

# 3. Analisis statis
flutter analyze

# 4. Menjalankan seluruh unit, widget, persistensi, dan performa test
flutter test

# 5. Menjalankan integration test pada emulator / perangkat Android yang terhubung
flutter test integration_test/app_e2e_test.dart

# 6. Build Android Release APK
flutter build apk --release
```

Output APK berada di `build/app/outputs/flutter-apk/app-release.apk`. Untuk distribusi resmi Play Store, ganti konfigurasi `signingConfig` pada `android/app/build.gradle.kts` dengan keystore rilis produksi milik Anda.

## Dokumentasi Tambahan
- [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md) — Rancangan arsitektur, akuntansi, dan peta jalan pengembangan.
- [DATABASE_SCHEMA.md](DATABASE_SCHEMA.md) — Skema lengkap 21 tabel SQLite, relasi, constraint, index, dan migrasi.
- [TASKS.md](TASKS.md) — Checklist progres pengerjaan per phase.
