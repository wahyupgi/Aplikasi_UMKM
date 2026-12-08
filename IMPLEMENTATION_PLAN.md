# IMPLEMENTATION_PLAN.md — UsahaFlow Mobile Application

## 1. Ringkasan Eksekutif & Tujuan Arsitektur

**UsahaFlow** adalah aplikasi Point of Sale (POS) dan manajemen keuangan **full offline** untuk UMKM perorangan (pedagang bakso, mie ayam, warung makan, kedai kopi, dan usaha mikro lainnya) pada platform **Android**.

Seluruh desain mengikuti prinsip:
- **100% Offline & Lokal**: Tidak ada backend, tidak ada REST API, tidak ada cloud database, dan tidak ada pengiriman data ke luar perangkat.
- **Single User & Single Business**: Sederhana bagi pengguna awam tanpa registrasi akun online.
- **Akurasi Akuntansi UMKM**: Pemisahan tegas antara Modal, Kas, Omzet, Penjualan Bersih, HPP, Laba Kotor, Laba Bersih, dan Pajak.
- **Isolasi Mode Aktual vs Simulasi**: Transaksi `DEMO` (termasuk QRIS simulasi) tidak pernah bercampur ke laporan keuangan aktual maupun mengurangi stok aktual.

---

## 2. Keputusan Arsitektur

### 2.1 Modular Feature-Based Architecture + Repository Pattern
Struktur folder dipisahkan secara tegas antara **core**, **features**, dan **shared**:

```text
lib/
├── main.dart
├── app.dart
├── core/
│   ├── constants/      # Konstanta aplikasi, rute, satuan, dan teks UI
│   ├── database/       # AppDatabase, schema, migrations, dan seeder
│   ├── exceptions/     # Typed exceptions (Validation, Stock, Duplicate, DB, Security, Backup)
│   ├── routes/         # Konfigurasi GoRouter (StatefulShellRoute 5 tab utama)
│   ├── services/       # AuditLogService & layanan lintas fitur
│   ├── theme/          # Material Design 3 Light & Dark theme (Emerald #059669, Slate #0F172A)
│   └── utils/          # CurrencyFormatter, DateFormatter, FixedPointMath, Validators, ID
├── features/
│   ├── onboarding/
│   ├── authentication/
│   ├── dashboard/
│   ├── cashier/
│   ├── products/
│   ├── inventory/
│   ├── finance/
│   ├── payments/
│   ├── transactions/
│   ├── reports/
│   └── settings/
└── shared/
    ├── models/
    ├── providers/      # Provider global (AppDatabase, ThemeMode, dll.)
    └── widgets/        # 13+ komponen UI reusable Material 3
```

Setiap feature mengikuti layering internal:
- `data/`: `models/`, `datasources/`, `repositories/` (akses SQLite parameterized, pemetaan baris SQLite ke entity/model).
- `domain/`: `entities/`, `services/` (perhitungan bisnis murni, validasi, aturan stok & HPP).
- `presentation/`: `pages/`, `providers/` (Riverpod), `widgets/` (UI bebas query SQLite dan bebas rumus akuntansi).

### 2.2 State Management & Routing
- **Riverpod (`flutter_riverpod`)**: Provider modular per fitur dengan `autoDispose` bila relevan, menghindari rebuild widget yang tidak perlu, dan memudahkan dependency injection pada unit/widget test (`ProviderScope(overrides: ...)`).
- **GoRouter**: `StatefulShellRoute.indexedStack` untuk mempertahankan state halaman pada 5 menu utama (`Beranda`, `Produk`, `Kasir`, `Laporan`, `Profil`) serta redirect terarah untuk Onboarding dan Kunci PIN (Phase 2).

---

## 3. Spesifikasi Akuntansi, Presisi Angka & Integritas Data

### 3.1 Representasi Nilai Moneter & Kuantitas
1. **Nominal Rupiah (`INTEGER`)**: Seluruh harga jual, diskon, pajak, total, uang diterima, kembalian, biaya operasional, dan modal disimpan dalam bilangan bulat Rupiah (`int`) untuk mencegah kesalahan floating-point (`0.1 + 0.2`).
2. **Kuantitas Pecahan & Biaya Satuan (`INTEGER` Milli-Unit, skala `1000`)**:
   - `1.000` unit disimpan sebagai `1000` milli-unit (mendukung presisi hingga `0.001`).
   - Konversi satuan konsisten ke satuan dasar:
     - `kg` → `g` (`× 1000`)
     - `l` → `ml` (`× 1000`)
     - `g`, `ml`, `pcs`, `porsi` → tetap dalam satuan dasar (`× 1`).
3. **Tarif Pajak (`INTEGER` Basis Points, skala `10000`)**:
   - `10%` disimpan sebagai `1000` bps.
   - Rumus pajak: `ROUND(Penjualan Bersih × rate_bps / 10000)`.
   - Label pajak dapat dikonfigurasi (default `Pajak`) dan dapat diaktifkan/dinonaktifkan pengguna.

### 3.2 Rumus Keuangan Baku
- **Kasir**:
  - `Subtotal = SUM(harga_jual × quantity)`
  - `Penjualan Bersih = Subtotal - Diskon` (validasi: `0 <= Diskon <= Subtotal`)
  - `Pajak = pajak_aktif ? ROUND(Penjualan Bersih × Tarif Pajak / 100) : 0`
  - `Grand Total = Penjualan Bersih + Pajak`
  - `Kembalian = Uang Diterima - Grand Total` (validasi Cash: `Uang Diterima >= Grand Total`)
- **Laporan Laba Rugi**:
  - `Omzet = SUM(Subtotal)` transaksi valid (bukan void/retur)
  - `Penjualan Bersih = Omzet - Total Diskon - Retur Penjualan`
  - `Total HPP = SUM(hpp_snapshot × quantity_terjual_bersih)`
  - `Laba Kotor = Penjualan Bersih - Total HPP`
  - `Laba Bersih = Laba Kotor + Pendapatan Lain - Biaya Operasional - Beban Lain`
  - `Gross Profit Margin = Penjualan Bersih > 0 ? (Laba Kotor / Penjualan Bersih × 100%) : 0%`
  - `Net Profit Margin = Penjualan Bersih > 0 ? (Laba Bersih / Penjualan Bersih × 100%) : 0%`
- **Weighted Average Cost (Bahan Baku)**:
  - `Nilai Persediaan Baru = (stok_lama_milli × avg_cost_lama_milli / 1_000_000) + total_biaya_beli_rp`
  - `Avg Cost Baru (milli/satuan dasar) = ROUND(Nilai Persediaan Baru × 1_000_000 / (stok_lama_milli + qty_masuk_base_milli))`
- **Aturan Anti Double-Counting**:
  - Pajak pungutan tidak dihitung sebagai omzet maupun laba.
  - Setoran modal bukan omzet; penarikan pemilik bukan biaya operasional.
  - Pembelian bahan baku dicatat sebagai arus kas keluar persediaan (`cash_movements`), sedangkan beban HPP baru diakui ketika produk terjual.

### 3.3 Atomic Checkout & Pencegahan Transaksi Ganda
- Checkout dibungkus dalam satu transaksi SQLite atomik (`db.transaction(...)`).
- Setiap sesi checkout membawa `idempotency_key` (`UNIQUE`) dan guard state loading di UI/provider untuk mencegah transaksi ganda akibat tap berulang.
- Jika validasi stok gagal atau penulisan salah satu tabel (`transactions`, `transaction_items`, `payments`, `stock_movements`, `cash_movements`) gagal, seluruh operasi di-rollback otomatis.

### 3.4 Pemisahan Mode `REAL` vs `DEMO`
- Setiap baris pada `transactions`, `payments`, `payment_sessions`, dan `cash_movements` memiliki kolom `is_simulation` (`0` = Aktual/`REAL`, `1` = Simulasi/`DEMO`).
- Transaksi QRIS simulasi (`qr_flutter`) wajib berstatus `is_simulation = 1`, menggunakan UUID + random nonce, berlabel `QRIS SIMULASI — Bukan QRIS pembayaran asli`, dan tidak pernah mengurangi stok aktual maupun masuk laporan aktual.

---

## 4. Keamanan, Backup & Performa

### 4.1 Keamanan PIN Lokal
- PIN 6 digit (opsional) di-hash menggunakan **SHA-256 + cryptographic random salt** (`crypto` + `Random.secure()`).
- Salt dan hash disimpan di `flutter_secure_storage` (Android Keystore-backed), tidak pernah dalam plaintext di SQLite maupun debug log.
- Pembatasan percobaan PIN (cooldown bertahap setelah percobaan gagal beruntun).

### 4.2 Backup & Restore Offline
- Format arsip **ZIP** (`archive`) berisi `usahaflow.db`, file media lokal (logo usaha & foto produk), dan `manifest.json` (versi aplikasi, versi skema DB, checksum/timestamp).
- Sebelum backup, jalankan `PRAGMA wal_checkpoint(TRUNCATE)` agar seluruh data WAL terkonsolidasi ke file utama.
- Sebelum restore: lakukan validasi ZIP & manifest, verifikasi struktur 21 tabel & `PRAGMA integrity_check` pada salinan temporer, serta buat **auto-backup pengaman** sebelum menimpa database aktif.

### 4.3 Performa pada Perangkat Entry-Level
- Tidak ada aset font eksternal/CDN yang memerlukan internet saat runtime.
- Pagination pada riwayat transaksi, `ListView.builder` / `GridView.builder`, indeks pada kolom tanggal/status/FK, serta kompresi gambar lokal tanpa menyimpan BLOB besar di SQLite.

---

## 5. Peta Jalan Implementasi (8 Phase)

| Phase | Fokus Utama | Status |
|---|---|---|
| **Phase 1** | Project Foundation (Flutter setup, docs, core utils, tema M3, SQLite 21 tabel + migrasi + seeder, reusable widgets, GoRouter shell, test pondasi) | Selesai |
| **Phase 2** | Onboarding, PIN Lokal & Manajemen Produk/Kategori (+ data demo opsional) | Selesai |
| **Phase 3** | Kasir (POS), Diskon, Pajak, Cash Payment, QRIS Simulasi, Riwayat Transaksi, Struk Digital | Selesai |
| **Phase 4** | Manajemen Keuangan (Modal, Pengeluaran, Pendapatan Lain, Arus Kas, HPP Manual, Laba Kotor & Bersih) | Selesai |
| **Phase 5** | Inventori & Bahan Baku (Pembelian, WAC, Konversi Satuan, Resep Produk, HPP Otomatis, Validasi & Pergerakan Stok) | Selesai |
| **Phase 6** | Dashboard Aktual & Laporan Analitik (`fl_chart`, ekspor PDF, Excel, CSV) | Selesai |
| **Phase 7** | Pengaturan Profil/Pajak/PIN/Tema & Backup/Restore/Reset Berlapis | Selesai |
| **Phase 8** | Pengujian Menyeluruh (Unit, Widget, Integration Android), Optimasi Performa & Build APK | Selesai |
