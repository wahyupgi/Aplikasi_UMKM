# TASKS.md — Checklist Implementasi UsahaFlow

## Setup Awal & Dokumentasi
- [x] Inisialisasi project Flutter Android (`usahaflow`) dan seluruh dependency stabil
- [x] Buat `IMPLEMENTATION_PLAN.md`
- [x] Buat `DATABASE_SCHEMA.md`
- [x] Buat `TASKS.md`
- [x] Buat `README.md`

## Phase 1 — Project Foundation
- [x] Periksa environment Flutter, Dart, dan Android SDK
- [x] Setup struktur folder modular (`core/`, `features/`, `shared/`) dan folder aset lokal
- [x] Setup `core/constants`, `core/exceptions`, `core/utils` (Rupiah, Tanggal Indonesia, Fixed-Point Math, Validator, ID)
- [x] Setup Material Design 3 Theme (Light & Dark, Emerald `#059669`, Slate `#0F172A`, Light bg `#F8FAFC`)
- [x] Setup SQLite `AppDatabase`, 21 tabel pada `database_schema.dart`, `database_migrations.dart`, dan `database_seeder.dart`
- [x] Setup `AuditLogService` dan Riverpod global providers (`appDatabaseProvider`, `themeModeProvider`)
- [x] Buat 13+ reusable widgets (`PrimaryButton`, `SecondaryButton`, `TextField`, `CurrencyField`, `ProductCard`, `FinancialSummaryCard`, `ConfirmationDialog`, `EmptyState`, `ErrorState`, `LoadingState`, `BottomSheet`, `StatusIndicator`, `Snackbar`)
- [x] Setup GoRouter dengan 5 bottom navigation utama (`Beranda`, `Produk`, `Kasir`, `Laporan`, `Profil`)
- [x] Buat unit test & widget test Phase 1, lolos `dart format`, `flutter analyze`, dan `flutter test`

## Phase 2 — Onboarding, PIN Lokal & Produk
- [x] Alur onboarding usaha awal + modal awal + pengaturan pajak + opsi data demo
- [x] PIN keamanan lokal 6 digit terenkripsi/ter-hash (`flutter_secure_storage`) + pembatasan percobaan + ubah PIN
- [x] CRUD kategori produk
- [x] CRUD produk (harga jual, HPP manual/resep, mode stok, status aktif, soft delete jika pernah ditransaksikan)
- [x] Pencarian produk & filter kategori
- [x] Data demo opsional (6 produk contoh)
- [x] Unit & widget test Phase 2

## Phase 3 — POS (Kasir), Pembayaran & Struk Digital
- [x] Halaman kasir grid + pencarian + filter kategori + keranjang interaktif
- [x] Catatan pesanan, nama pelanggan (opsional), nomor meja (opsional)
- [x] Diskon nominal & persentase + pajak dapat dikonfigurasi
- [x] Validasi checkout & pencegahan transaksi ganda (idempotency)
- [x] Pembayaran Cash (uang cepat, kembalian, validasi kurang bayar)
- [x] Pembayaran QRIS Simulasi (`qr_flutter`, UUID + nonce, status PENDING/SUCCESS/CANCELLED, terpisah dari data aktual)
- [x] Riwayat transaksi (filter, pagination, detail, void/retur anti-duplikat)
- [x] Struk digital (preview, watermark simulasi, simpan PDF, bagikan)
- [x] Unit & widget test Phase 3

## Phase 4 — Manajemen Keuangan
- [x] Manajemen modal usaha (awal, tambah modal, tarik pemilik, riwayat)
- [x] Pencatatan pengeluaran & CRUD kategori pengeluaran (9 kategori bawaan)
- [x] Pencatatan pendapatan lain
- [x] Buku arus kas & perhitungan laba kotor / laba bersih bebas double-counting
- [x] Unit & widget test Phase 4

## Phase 5 — Inventori & Bahan Baku
- [x] Master bahan baku & supplier opsional
- [x] Konversi satuan (`g`/`kg`, `ml`/`l`, `pcs`, `porsi`) & Weighted Average Cost (WAC)
- [x] Pembelian bahan baku & penyesuaian stok + riwayat pergerakan stok
- [x] Resep produk & perhitungan HPP otomatis
- [x] Pengurangan stok atomik sesuai mode (`NONE`, `DIRECT`, `RECIPE`) hanya untuk transaksi aktual
- [x] Unit & widget test Phase 5

## Phase 6 — Dashboard Aktual & Laporan Analitik
- [x] Dashboard aktual dari SQLite (KPI keuangan, peringatan stok menipis, produk terlaris, transaksi terakhir, quick actions)
- [x] Grafik `fl_chart` (penjualan 7 hari/periode, laba kotor & bersih, pie metode pembayaran, grafik pengeluaran)
- [x] Laporan lengkap (harian/mingguan/bulanan/tahunan/custom, laba rugi, modal, pengeluaran, arus kas, stok, simulasi)
- [x] Ekspor laporan ke PDF, Excel, dan CSV
- [x] Unit & widget test Phase 6

## Phase 7 — Pengaturan & Backup/Restore
- [x] Pengaturan profil usaha, pajak, mode tema, dan keamanan PIN
- [x] Backup ZIP (SQLite WAL checkpoint + foto/logo + manifest) via `file_picker`
- [x] Pengingat backup lokal berkala & info backup terakhir
- [x] Restore aman (auto-backup sebelum restore + validasi versi & integritas SQLite)
- [x] Reset data dengan konfirmasi berlapis
- [x] Unit & widget test Phase 7

## Phase 8 — Pengujian Menyeluruh, Optimasi & Rilis APK
- [x] Integration test end-to-end disiapkan (`integration_test/app_e2e_test.dart`, lolos `flutter analyze`; eksekusi runtime membutuhkan emulator/perangkat Android terhubung)
- [x] Uji mode pesawat (100% offline, 0 izin `INTERNET`, 0 koneksi jaringan) & persistensi data setelah aplikasi ditutup
- [x] Optimasi performa (kompresi gambar, pagination, rebuild & volume 150 transaksi)
- [x] Build Android APK (`flutter build apk --release`) dan verifikasi (`app-release.apk`, 58.9 MB)
- [x] Finalisasi dokumentasi `README.md`
