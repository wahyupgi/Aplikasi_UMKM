# UsahaFlow — Aplikasi Kasir (POS) & Manajemen Keuangan UMKM Offline

**UsahaFlow** adalah aplikasi mobile Android berbasis **Flutter** dan **SQLite** untuk membantu pelaku UMKM perorangan (warung bakso, mie ayam, warung makan, kedai kopi, dll.) mencatat penjualan kasir, stok bahan baku & resep HPP otomatis, modal, pengeluaran, arus kas, dan laporan laba rugi **100% tanpa koneksi internet**.

---

## Panduan Cara Penggunaan Aplikasi

### 1. Instalasi di HP Android
1. Salin file `build/app/outputs/flutter-apk/app-release.apk` ke HP Android Anda.
2. Ketuk file APK tersebut lalu izinkan instalasi dari sumber tidak dikenal (*Install unknown apps*) jika diminta.
3. Buka **UsahaFlow** — aplikasi langsung siap digunakan tanpa registrasi akun dan tanpa internet.

---

### 2. Pengaturan Awal (Onboarding)
Saat pertama kali membuka aplikasi, selesaikan langkah onboarding berikut:
1. **Profil Usaha**: Isi nama usaha, nama pemilik, dan jenis usaha (opsional: alamat, nomor telepon, dan logo usaha).
2. **Modal Awal & Pajak**: Masukkan nominal modal awal usaha (opsional) serta aktifkan/nonaktifkan pajak transaksi beserta label & tarifnya (misalnya Pajak/PB1 10%).
3. **Data Contoh Produk (Opsional)**: Anda dapat mencentang opsi muat **6 produk contoh** (`Bakso Jumbo`, `Bakso Biasa`, `Mie Ayam`, `Es Teh`, `Es Jeruk`, `Air Mineral`) untuk langsung mencoba aplikasi, atau mulai dengan daftar kosong.
4. **Keamanan PIN (Opsional)**: Aktifkan PIN 6 digit untuk mengunci akses aplikasi di perangkat Anda.

---

### 3. Navigasi Utama (5 Tab Bawah)

| Tab | Fungsi Utama |
| --- | --- |
| **Beranda** | Ringkasan saldo kas, modal disetor, omzet & laba bersih hari ini, peringatan stok menipis, grafik penjualan 7 hari, produk terlaris, transaksi terakhir, dan tombol Aksi Cepat. |
| **Produk** | Mengelola daftar menu/produk dan kategori (tambah, ubah, foto produk, harga jual, HPP, ketersediaan, serta resep). |
| **Kasir** | Melakukan transaksi penjualan cepat, mengatur jumlah pesanan langsung pada kartu menu (`-` / `+`), memilih mode **Aktual** / **Simulasi**, dan mengakses **Riwayat Transaksi**. |
| **Laporan** | Melihat laporan analitik 5 tab (`Ringkasan`, `Laba Rugi`, `Penjualan`, `Keuangan`, `Stok`) berdasarkan periode dan mengekspornya ke **PDF**, **Excel (`.xlsx`)**, atau **CSV**. |
| **Profil** | Mengubah profil & logo usaha, pengaturan pajak, PIN keamanan, memuat produk contoh, mengganti tema (**Terang** / **Gelap** / **Sistem**), serta **Backup, Restore & Reset Data**. |

---

### 4. Mengelola Produk, Bahan Baku & Resep
- **Tambah / Ubah Produk**: Buka tab **Produk** (atau ketuk **Tambah Produk** di **Beranda**), isi nama, kategori, satuan, harga jual, dan pilih foto produk dari galeri/kamera.
- **Mode Stok Produk**:
  - **Tanpa Stok (`NONE`)**: Produk selalu tersedia tanpa pemotongan stok otomatis.
  - **Stok Langsung (`DIRECT`)**: Stok dipotong langsung per unit terjual dan dicek saat transaksi di mode **Aktual**.
  - **Berbasis Resep (`RECIPE`)**: Tentukan takaran bahan baku pada produk; HPP dihitung otomatis dari *Weighted Average Cost* (WAC) bahan baku, dan stok bahan terpotong otomatis saat penjualan.
- **Bahan Baku & Pembelian**: Ketuk **Bahan Baku & Stok** atau **Pembelian Bahan** di **Beranda → Aksi Cepat** untuk menambah bahan baku, supplier, konversi satuan (`kg`/`g`, `l`/`ml`, `pcs`, `porsi`), serta mencatat pembelian stok.

> **Catatan**: Produk yang sudah pernah dipakai dalam transaksi tidak dihapus permanen agar riwayat transaksi dan laporan historis tetap akurat.

---

### 5. Bertransaksi di Halaman Kasir (POS)
1. Buka tab **Kasir**.
2. Gunakan kolom **Cari menu / produk** atau chip kategori (`Semua`, `Makanan`, `Minuman`, dst.) untuk menemukan menu dengan cepat.
3. Ketuk kartu menu atau tombol **`+ Tambah`** untuk memasukkan menu ke keranjang.
4. Setelah dipilih, kartu menu menampilkan kontrol stepper **`-` | jumlah | `+`**:
   - Ketuk **`+`** (atau ketuk kartu) untuk menambah jumlah pesanan.
   - Ketuk **`-`** untuk mengurangi jumlah; mengurangi dari `1` otomatis menghapus item dari keranjang.
5. Ketuk tombol **`Checkout`** di panel bawah untuk membuka rincian keranjang:
   - Atur **Diskon** (nominal atau persentase), **Catatan Pesanan**, serta **Nama Pelanggan** / **Nomor Meja** (opsional).
   - Pilih metode pembayaran **Bayar Tunai (Cash)** (masukkan uang diterima untuk menghitung kembalian) atau **QRIS Simulasi** (QR lokal untuk simulasi pembayaran).
6. Setelah pembayaran selesai, **Struk Digital** langsung muncul dan dapat disimpan sebagai **PDF**, dicetak, atau dibagikan.

#### Mode Aktual vs Simulasi & Riwayat Transaksi
- **Chip Mode (`Aktual` / `Simulasi`)** di kanan atas halaman Kasir: gunakan **Simulasi** untuk latihan kasir atau uji coba tanpa memengaruhi saldo kas, stok aktual, maupun laporan aktual.
- **Ikon Struk (`Riwayat Transaksi`)** di pojok kanan atas: melihat daftar transaksi sebelumnya, membuka kembali struk digital, atau memproses **Void / Retur**.

---

### 6. Mencatat Keuangan Usaha (Modal, Pengeluaran, Arus Kas)
Gunakan tombol di **Beranda → Aksi Cepat** atau ketuk kartu ringkasan di **Beranda**:
- **Tambah Modal**: Mencatat setoran modal baru atau penarikan modal pemilik (terpisah dari omzet dan laba).
- **Catat Pengeluaran**: Mencatat biaya operasional usaha (9 kategori bawaan seperti bahan bakar, sewa, listrik, gaji, atau kategori custom).
- **Saldo Kas Usaha** (ketuk kartu): Melihat buku besar **Arus Kas** lengkap (uang masuk & uang keluar).
- **Keuangan & Laba Rugi**: Melihat ringkasan omzet, HPP, laba kotor, pengeluaran, pendapatan lain, dan laba bersih.

---

### 7. Melihat Laporan & Ekspor (PDF / Excel / CSV)
1. Buka tab **Laporan**.
2. Pilih mode data (**Aktual** atau **Simulasi**) dan rentang waktu (**Hari Ini**, `7 Hari`, **Bulan Ini**, **Tahun Ini**, atau **Custom**).
3. Geser atau ketuk tab laporan yang tersedia: **Ringkasan**, **Laba Rugi**, **Penjualan**, **Keuangan**, dan **Stok**.
4. Gunakan tombol ekspor untuk menyimpan atau membagikan laporan dalam format **PDF**, **Excel (`.xlsx`)**, atau **CSV**.

---

### 8. Pengaturan, Keamanan PIN, Backup & Restore
Buka tab **Profil**:
- **Edit Profil Usaha**: Ubah nama usaha, pemilik, alamat, telepon, dan logo (otomatis tampil di struk).
- **Pengaturan Pajak**: Aktif/nonaktifkan pajak transaksi, ubah nama pajak, serta persentase tarifnya.
- **Keamanan PIN Lokal**: Aktifkan, ubah, atau nonaktifkan PIN 6 digit (dilindungi batas 5 kali percobaan gagal dengan jeda tunggu bertingkat).
- **Tampilan Aplikasi**: Pilih tema **Terang**, **Gelap**, atau **Ikuti Sistem**.
- **Backup, Restore & Reset Data**:
  - **Backup ZIP Lokal**: Menyimpan seluruh database SQLite, foto produk/logo, dan file validasi `manifest.json` ke satu arsip `.zip`.
  - **Restore Aman**: Memulihkan data dari file backup `.zip` dengan validasi integritas otomatis (dan membuat *auto-backup* pengaman sebelum menimpa data saat ini).
  - **Reset Data**: Menghapus seluruh data usaha secara bersih dengan konfirmasi mengetik `RESET DATA` dan mengarahkan kembali ke Onboarding.

> **Penting**: Karena aplikasi 100% offline dan semua data tersimpan di memori internal perangkat, **buatlah Backup ZIP secara berkala** dan simpan salinan file `.zip` tersebut di luar HP (Google Drive pribadi, flashdisk, atau PC) sebelum mengganti HP atau meng-uninstall aplikasi.

---

## Fitur Utama

1. **100% Offline & Privasi Penuh** — Seluruh data tersimpan lokal di SQLite perangkat (`usahaflow.db` dengan mode WAL & `PRAGMA foreign_keys = ON`) tanpa backend, REST API, maupun izin `INTERNET`.
2. **Keamanan PIN Lokal** — PIN 6 digit di-hash menggunakan SHA-256 + random salt (10.000 iterasi) di `flutter_secure_storage`.
3. **Produk, Bahan Baku, Resep & HPP Otomatis** — Mendukung foto lokal, konversi satuan (`kg`/`g`, `l`/`ml`, `pcs`, `porsi`), serta perhitungan *Weighted Average Cost* (WAC).
4. **Kasir Cepat & Pemisahan Simulasi** — Checkout atomik anti-duplikat (`idempotency_key`), Tunai & QRIS Simulasi lokal, Void/Retur, dan struk PDF tanpa membocorkan HPP ke pelanggan.
5. **Akuntansi UMKM Rapi** — Pemisahan tegas antara Modal, Saldo Kas, Omzet, HPP, Laba Kotor, Pengeluaran, Pembelian Bahan, Pajak Pungutan, dan Laba Bersih.
6. **Laporan & Ekspor Multi-Format** — Grafik `fl_chart` dan ekspor laporan ke PDF, Excel (`.xlsx`), serta CSV.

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
└── pubspec.yaml
```

---

## Panduan Developer (Menjalankan, Menguji & Build APK)

```bash
# 1. Mengunduh dependency
flutter pub get

# 2. Format kode sumber Dart
dart format lib test integration_test

# 3. Analisis statis
flutter analyze

# 4. Menjalankan seluruh unit, widget, persistensi, dan performa test
flutter test

# 5. Menjalankan langsung ke HP Android yang terhubung USB Debugging (hot reload)
flutter run

# 6. Menjalankan integration test pada emulator / perangkat Android yang terhubung
flutter test integration_test/app_e2e_test.dart

# 7. Build Android Release APK
flutter build apk --release
```

Output APK berada di `build/app/outputs/flutter-apk/app-release.apk`. Untuk distribusi resmi Play Store, ganti konfigurasi `signingConfig` pada `android/app/build.gradle.kts` dengan keystore rilis produksi milik Anda.
