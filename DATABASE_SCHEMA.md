# DATABASE_SCHEMA.md — Desain Database SQLite UsahaFlow

## 1. Prinsip & Konfigurasi Database

- **Engine**: SQLite via `sqflite` (`sqflite_common_ffi` untuk unit/widget test).
- **File Database**: `usahaflow.db` di direktori aplikasi privat.
- **Versi Skema Saat Ini**: `1`.
- **Pragma Wajib (`onConfigure`)**:
  - `PRAGMA foreign_keys = ON;` (dijalankan pada setiap koneksi).
  - `PRAGMA journal_mode = WAL;` (dijalankan via `rawQuery` untuk database non-memori agar transaksi cepat dan tahan crash).
  - `PRAGMA busy_timeout = 5000;` (mencegah lock error sementara).
- **Primary Key**: UUID v4 (`TEXT PRIMARY KEY`) untuk seluruh entitas bisnis.
- **Tipe Data Moneter & Presisi**:
  - Nominal Rupiah: `INTEGER` (nilai bulat Rupiah, tanpa floating point).
  - Kuantitas & biaya satuan bahan baku: `INTEGER` dalam **milli-unit** (`1000 = 1.000`).
  - Tarif pajak: `INTEGER` dalam **basis points** (`1000 = 10.00%`).
  - Timestamp: `TEXT` ISO-8601 UTC + kolom `business_date TEXT` (`YYYY-MM-DD` waktu lokal) pada tabel transaksional untuk query laporan harian yang akurat dan cepat.
- **Soft Delete**: Master data yang sudah direferensikan (`categories`, `products`, `ingredients`, `expense_categories`, `suppliers`) menggunakan `is_active` (`0/1`) atau `deleted_at` dan tidak boleh dihapus permanen jika sudah memiliki riwayat transaksi.

---

## 2. Daftar Lengkap 21 Tabel

### 2.1 `business_profiles`
Menyimpan profil usaha tunggal milik pengguna.
- `id TEXT PRIMARY KEY` (UUID)
- `business_name TEXT NOT NULL`
- `owner_name TEXT NOT NULL`
- `business_type TEXT NOT NULL`
- `address TEXT`
- `phone TEXT`
- `logo_path TEXT` (path file lokal, bukan BLOB)
- `created_at TEXT NOT NULL`
- `updated_at TEXT NOT NULL`

### 2.2 `app_settings`
Konfigurasi key-value aplikasi lokal (pajak, mode tema, status onboarding, status PIN, mode transaksi, pengingat backup, tanggal backup terakhir).
- `key TEXT PRIMARY KEY`
- `value TEXT NOT NULL`
- `updated_at TEXT NOT NULL`

### 2.3 `categories`
Kategori produk (contoh: Makanan, Minuman).
- `id TEXT PRIMARY KEY`
- `name TEXT NOT NULL`
- `sort_order INTEGER NOT NULL DEFAULT 0`
- `is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1))`
- `is_demo INTEGER NOT NULL DEFAULT 0 CHECK (is_demo IN (0, 1))`
- `created_at TEXT NOT NULL`
- `updated_at TEXT NOT NULL`

### 2.4 `products`
Master produk yang dijual di kasir.
- `id TEXT PRIMARY KEY`
- `category_id TEXT REFERENCES categories(id) ON DELETE SET NULL`
- `name TEXT NOT NULL`
- `sku TEXT`
- `image_path TEXT` (path file lokal terkompresi)
- `selling_price INTEGER NOT NULL CHECK (selling_price >= 0)`
- `hpp_amount INTEGER NOT NULL DEFAULT 0 CHECK (hpp_amount >= 0)`
- `hpp_method TEXT NOT NULL DEFAULT 'MANUAL' CHECK (hpp_method IN ('MANUAL', 'RECIPE'))`
- `unit TEXT NOT NULL DEFAULT 'porsi'`
- `description TEXT`
- `stock_mode TEXT NOT NULL DEFAULT 'NONE' CHECK (stock_mode IN ('NONE', 'DIRECT', 'RECIPE'))`
- `stock_qty_milli INTEGER NOT NULL DEFAULT 0 CHECK (stock_qty_milli >= 0)`
- `min_stock_milli INTEGER NOT NULL DEFAULT 0 CHECK (min_stock_milli >= 0)`
- `is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1))`
- `is_available INTEGER NOT NULL DEFAULT 1 CHECK (is_available IN (0, 1))`
- `is_demo INTEGER NOT NULL DEFAULT 0 CHECK (is_demo IN (0, 1))`
- `created_at TEXT NOT NULL`
- `updated_at TEXT NOT NULL`

### 2.5 `ingredients`
Master bahan baku beserta stok dan biaya rata-rata tertimbang (Weighted Average Cost).
- `id TEXT PRIMARY KEY`
- `name TEXT NOT NULL`
- `base_unit TEXT NOT NULL CHECK (base_unit IN ('g', 'ml', 'pcs', 'porsi'))`
- `stock_qty_milli INTEGER NOT NULL DEFAULT 0 CHECK (stock_qty_milli >= 0)`
- `min_stock_milli INTEGER NOT NULL DEFAULT 0 CHECK (min_stock_milli >= 0)`
- `last_unit_cost_milli INTEGER NOT NULL DEFAULT 0 CHECK (last_unit_cost_milli >= 0)`
- `avg_unit_cost_milli INTEGER NOT NULL DEFAULT 0 CHECK (avg_unit_cost_milli >= 0)`
- `default_supplier_id TEXT REFERENCES suppliers(id) ON DELETE SET NULL`
- `last_purchased_at TEXT`
- `is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1))`
- `created_at TEXT NOT NULL`
- `updated_at TEXT NOT NULL`

### 2.6 `product_recipes`
Komposisi bahan baku per 1 satuan produk (digunakan saat `hpp_method = 'RECIPE'` atau `stock_mode = 'RECIPE'`).
- `id TEXT PRIMARY KEY`
- `product_id TEXT NOT NULL REFERENCES products(id) ON DELETE CASCADE`
- `ingredient_id TEXT NOT NULL REFERENCES ingredients(id) ON DELETE RESTRICT`
- `quantity_base_milli INTEGER NOT NULL CHECK (quantity_base_milli > 0)`
- `input_unit TEXT NOT NULL CHECK (input_unit IN ('g', 'kg', 'ml', 'l', 'pcs', 'porsi'))`
- `input_quantity_milli INTEGER NOT NULL CHECK (input_quantity_milli > 0)`
- `created_at TEXT NOT NULL`
- `updated_at TEXT NOT NULL`
- `UNIQUE (product_id, ingredient_id)`

### 2.7 `suppliers`
Daftar pemasok bahan baku (opsional).
- `id TEXT PRIMARY KEY`
- `name TEXT NOT NULL`
- `phone TEXT`
- `address TEXT`
- `notes TEXT`
- `is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1))`
- `created_at TEXT NOT NULL`
- `updated_at TEXT NOT NULL`

### 2.8 `purchases`
Header pembelian persediaan bahan baku.
- `id TEXT PRIMARY KEY`
- `purchase_number TEXT NOT NULL UNIQUE`
- `supplier_id TEXT REFERENCES suppliers(id) ON DELETE SET NULL`
- `purchase_date TEXT NOT NULL` (`YYYY-MM-DD`)
- `total_amount INTEGER NOT NULL CHECK (total_amount >= 0)`
- `notes TEXT`
- `created_at TEXT NOT NULL`
- `updated_at TEXT NOT NULL`

### 2.9 `purchase_items`
Detail item pembelian bahan baku (menyimpan konversi ke satuan dasar dan total biaya).
- `id TEXT PRIMARY KEY`
- `purchase_id TEXT NOT NULL REFERENCES purchases(id) ON DELETE CASCADE`
- `ingredient_id TEXT NOT NULL REFERENCES ingredients(id) ON DELETE RESTRICT`
- `input_quantity_milli INTEGER NOT NULL CHECK (input_quantity_milli > 0)`
- `input_unit TEXT NOT NULL CHECK (input_unit IN ('g', 'kg', 'ml', 'l', 'pcs', 'porsi'))`
- `base_quantity_milli INTEGER NOT NULL CHECK (base_quantity_milli > 0)`
- `unit_cost_base_milli INTEGER NOT NULL CHECK (unit_cost_base_milli >= 0)`
- `total_cost INTEGER NOT NULL CHECK (total_cost >= 0)`
- `created_at TEXT NOT NULL`

### 2.10 `stock_movements`
Buku besar seluruh pergerakan stok produk jadi (`DIRECT`) maupun bahan baku (`INGREDIENT`).
- `id TEXT PRIMARY KEY`
- `item_type TEXT NOT NULL CHECK (item_type IN ('PRODUCT', 'INGREDIENT'))`
- `product_id TEXT REFERENCES products(id) ON DELETE RESTRICT`
- `ingredient_id TEXT REFERENCES ingredients(id) ON DELETE RESTRICT`
- `movement_type TEXT NOT NULL CHECK (movement_type IN ('PURCHASE', 'SALE', 'ADJUSTMENT_IN', 'ADJUSTMENT_OUT', 'REVERSAL_IN', 'INITIAL'))`
- `quantity_delta_milli INTEGER NOT NULL CHECK (quantity_delta_milli != 0)`
- `balance_after_milli INTEGER NOT NULL CHECK (balance_after_milli >= 0)`
- `unit_cost_milli INTEGER NOT NULL DEFAULT 0 CHECK (unit_cost_milli >= 0)`
- `reference_type TEXT` (`PURCHASE`, `TRANSACTION`, `REVERSAL`, `MANUAL`)
- `reference_id TEXT`
- `notes TEXT`
- `created_at TEXT NOT NULL`

### 2.11 `transactions`
Header transaksi penjualan POS (baik `REAL` maupun `DEMO`, dipisahkan tegas oleh `is_simulation`).
- `id TEXT PRIMARY KEY`
- `transaction_number TEXT NOT NULL UNIQUE`
- `idempotency_key TEXT NOT NULL UNIQUE`
- `business_date TEXT NOT NULL` (`YYYY-MM-DD`)
- `customer_name TEXT`
- `table_number TEXT`
- `order_notes TEXT`
- `subtotal INTEGER NOT NULL CHECK (subtotal >= 0)`
- `discount_type TEXT NOT NULL DEFAULT 'NONE' CHECK (discount_type IN ('NONE', 'NOMINAL', 'PERCENT'))`
- `discount_value INTEGER NOT NULL DEFAULT 0 CHECK (discount_value >= 0)`
- `discount_amount INTEGER NOT NULL DEFAULT 0 CHECK (discount_amount >= 0 AND discount_amount <= subtotal)`
- `net_sales INTEGER NOT NULL CHECK (net_sales >= 0)`
- `tax_enabled INTEGER NOT NULL DEFAULT 0 CHECK (tax_enabled IN (0, 1))`
- `tax_label TEXT NOT NULL DEFAULT 'Pajak'`
- `tax_rate_bps INTEGER NOT NULL DEFAULT 0 CHECK (tax_rate_bps >= 0)`
- `tax_amount INTEGER NOT NULL DEFAULT 0 CHECK (tax_amount >= 0)`
- `grand_total INTEGER NOT NULL CHECK (grand_total >= 0)`
- `total_hpp INTEGER NOT NULL DEFAULT 0 CHECK (total_hpp >= 0)`
- `gross_profit INTEGER NOT NULL DEFAULT 0`
- `payment_method TEXT NOT NULL CHECK (payment_method IN ('CASH', 'QRIS_SIMULATION'))`
- `payment_status TEXT NOT NULL CHECK (payment_status IN ('PENDING', 'PAID', 'CANCELLED', 'VOIDED', 'RETURNED'))`
- `is_simulation INTEGER NOT NULL DEFAULT 0 CHECK (is_simulation IN (0, 1))`
- `created_at TEXT NOT NULL`
- `updated_at TEXT NOT NULL`

### 2.12 `transaction_items`
Detail item transaksi dengan **snapshot** nama, harga jual, dan HPP pada saat transaksi terjadi agar perubahan master produk tidak mengubah laporan historis.
- `id TEXT PRIMARY KEY`
- `transaction_id TEXT NOT NULL REFERENCES transactions(id) ON DELETE CASCADE`
- `product_id TEXT REFERENCES products(id) ON DELETE RESTRICT`
- `product_name_snapshot TEXT NOT NULL`
- `unit_snapshot TEXT NOT NULL`
- `stock_mode_snapshot TEXT NOT NULL CHECK (stock_mode_snapshot IN ('NONE', 'DIRECT', 'RECIPE'))`
- `selling_price_snapshot INTEGER NOT NULL CHECK (selling_price_snapshot >= 0)`
- `hpp_snapshot INTEGER NOT NULL CHECK (hpp_snapshot >= 0)`
- `quantity INTEGER NOT NULL CHECK (quantity > 0)`
- `line_subtotal INTEGER NOT NULL CHECK (line_subtotal >= 0)`
- `line_hpp INTEGER NOT NULL CHECK (line_hpp >= 0)`
- `created_at TEXT NOT NULL`

### 2.13 `payments`
Catatan pembayaran transaksi.
- `id TEXT PRIMARY KEY`
- `transaction_id TEXT NOT NULL REFERENCES transactions(id) ON DELETE CASCADE`
- `payment_method TEXT NOT NULL CHECK (payment_method IN ('CASH', 'QRIS_SIMULATION'))`
- `status TEXT NOT NULL CHECK (status IN ('PENDING', 'SUCCESS', 'CANCELLED', 'REVERSED'))`
- `amount_due INTEGER NOT NULL CHECK (amount_due >= 0)`
- `amount_received INTEGER NOT NULL DEFAULT 0 CHECK (amount_received >= 0)`
- `change_amount INTEGER NOT NULL DEFAULT 0 CHECK (change_amount >= 0)`
- `is_simulation INTEGER NOT NULL DEFAULT 0 CHECK (is_simulation IN (0, 1))`
- `paid_at TEXT`
- `created_at TEXT NOT NULL`

### 2.14 `payment_sessions`
Sesi pembayaran QRIS simulasi (`qr_flutter`) lengkap dengan UUID, random nonce, payload demo, dan status `PENDING`/`SUCCESS`/`CANCELLED`.
- `id TEXT PRIMARY KEY`
- `transaction_id TEXT REFERENCES transactions(id) ON DELETE CASCADE`
- `reference_code TEXT NOT NULL`
- `nonce TEXT NOT NULL`
- `qr_payload TEXT NOT NULL`
- `amount INTEGER NOT NULL CHECK (amount >= 0)`
- `status TEXT NOT NULL CHECK (status IN ('PENDING', 'SUCCESS', 'CANCELLED'))`
- `is_simulation INTEGER NOT NULL DEFAULT 1 CHECK (is_simulation = 1)`
- `expires_at TEXT`
- `created_at TEXT NOT NULL`
- `updated_at TEXT NOT NULL`

### 2.15 `expense_categories`
Kategori biaya operasional (9 bawaan + dapat ditambah/diubah pengguna).
- `id TEXT PRIMARY KEY`
- `name TEXT NOT NULL`
- `is_default INTEGER NOT NULL DEFAULT 0 CHECK (is_default IN (0, 1))`
- `is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1))`
- `created_at TEXT NOT NULL`
- `updated_at TEXT NOT NULL`

### 2.16 `expenses`
Pencatatan biaya operasional & beban lain (di luar pembelian persediaan yang sudah masuk ke `purchases`).
- `id TEXT PRIMARY KEY`
- `expense_category_id TEXT NOT NULL REFERENCES expense_categories(id) ON DELETE RESTRICT`
- `expense_date TEXT NOT NULL` (`YYYY-MM-DD`)
- `amount INTEGER NOT NULL CHECK (amount > 0)`
- `expense_type TEXT NOT NULL DEFAULT 'OPERATIONAL' CHECK (expense_type IN ('OPERATIONAL', 'OTHER'))`
- `notes TEXT`
- `created_at TEXT NOT NULL`
- `updated_at TEXT NOT NULL`

### 2.17 `other_incomes`
Pendapatan lain di luar penjualan produk POS.
- `id TEXT PRIMARY KEY`
- `income_date TEXT NOT NULL` (`YYYY-MM-DD`)
- `title TEXT NOT NULL`
- `amount INTEGER NOT NULL CHECK (amount > 0)`
- `notes TEXT`
- `created_at TEXT NOT NULL`
- `updated_at TEXT NOT NULL`

### 2.18 `capital_movements`
Pencatatan modal awal, penambahan modal, dan penarikan modal pemilik.
- `id TEXT PRIMARY KEY`
- `movement_type TEXT NOT NULL CHECK (movement_type IN ('INITIAL', 'DEPOSIT', 'WITHDRAWAL'))`
- `movement_date TEXT NOT NULL` (`YYYY-MM-DD`)
- `amount INTEGER NOT NULL CHECK (amount > 0)`
- `notes TEXT`
- `created_at TEXT NOT NULL`
- `updated_at TEXT NOT NULL`

### 2.19 `cash_movements`
Buku besar arus kas aktual maupun simulasi untuk perhitungan saldo kas yang akurat dan transparan.
- `id TEXT PRIMARY KEY`
- `movement_date TEXT NOT NULL` (`YYYY-MM-DD`)
- `direction TEXT NOT NULL CHECK (direction IN ('IN', 'OUT'))`
- `source_type TEXT NOT NULL CHECK (source_type IN ('CAPITAL_IN', 'CAPITAL_OUT', 'SALE', 'OTHER_INCOME', 'PURCHASE', 'EXPENSE', 'REVERSAL'))`
- `source_id TEXT NOT NULL`
- `amount INTEGER NOT NULL CHECK (amount > 0)`
- `description TEXT NOT NULL`
- `is_simulation INTEGER NOT NULL DEFAULT 0 CHECK (is_simulation IN (0, 1))`
- `created_at TEXT NOT NULL`

### 2.20 `transaction_reversals`
Catatan void atau retur transaksi penjualan (`UNIQUE(transaction_id)` mencegah pembatalan/retur ganda).
- `id TEXT PRIMARY KEY`
- `transaction_id TEXT NOT NULL UNIQUE REFERENCES transactions(id) ON DELETE RESTRICT`
- `reversal_type TEXT NOT NULL CHECK (reversal_type IN ('VOID', 'RETURN'))`
- `reason TEXT NOT NULL`
- `reversed_amount INTEGER NOT NULL CHECK (reversed_amount >= 0)`
- `reversed_hpp INTEGER NOT NULL DEFAULT 0 CHECK (reversed_hpp >= 0)`
- `is_simulation INTEGER NOT NULL DEFAULT 0 CHECK (is_simulation IN (0, 1))`
- `created_at TEXT NOT NULL`

### 2.21 `audit_logs`
Jejak aktivitas penting (onboarding, perubahan PIN, perubahan produk, transaksi, void/retur, backup/restore/reset) tanpa menyimpan PIN atau data sensitif.
- `id TEXT PRIMARY KEY`
- `action TEXT NOT NULL`
- `entity_type TEXT NOT NULL`
- `entity_id TEXT`
- `summary TEXT NOT NULL`
- `metadata_json TEXT`
- `created_at TEXT NOT NULL`

---

## 3. Strategi Index

Indeks dibuat pada kolom yang sering difilter atau di-join:
- `idx_products_category_active` (`products(category_id, is_active, is_demo)`)
- `idx_products_name` (`products(name)`)
- `idx_product_recipes_product` (`product_recipes(product_id)`)
- `idx_product_recipes_ingredient` (`product_recipes(ingredient_id)`)
- `idx_purchases_date` (`purchases(purchase_date)`)
- `idx_purchase_items_purchase` (`purchase_items(purchase_id)`)
- `idx_stock_movements_product_date` (`stock_movements(product_id, created_at)`)
- `idx_stock_movements_ingredient_date` (`stock_movements(ingredient_id, created_at)`)
- `idx_transactions_date_sim_status` (`transactions(business_date, is_simulation, payment_status)`)
- `idx_transactions_created_at` (`transactions(created_at DESC)`)
- `idx_transaction_items_txn` (`transaction_items(transaction_id)`)
- `idx_transaction_items_product` (`transaction_items(product_id)`)
- `idx_payments_txn` (`payments(transaction_id)`)
- `idx_payment_sessions_txn` (`payment_sessions(transaction_id, status)`)
- `idx_expenses_date_cat` (`expenses(expense_date, expense_category_id)`)
- `idx_other_incomes_date` (`other_incomes(income_date)`)
- `idx_capital_movements_date` (`capital_movements(movement_date, movement_type)`)
- `idx_cash_movements_date_sim` (`cash_movements(movement_date, is_simulation, direction)`)
- `idx_audit_logs_created_at` (`audit_logs(created_at DESC)`)

---

## 4. Transaksi Atomik & Strategi Migrasi

### 4.1 Checkout Atomik
Saat checkout berjalan di dalam `AppDatabase.runInTransaction((txn) async { ... })`:
1. Cek `idempotency_key` untuk mencegah duplikasi.
2. Validasi seluruh item (aktif, quantity > 0, stok mencukupi jika `is_simulation == 0` dan `stock_mode != 'NONE'`).
3. Simpan header `transactions` dan detail `transaction_items` (lengkap dengan snapshot harga & HPP).
4. Simpan `payments` (dan `payment_sessions` jika `QRIS_SIMULATION`).
5. Jika `is_simulation == 0` dan pembayaran berhasil:
   - Kurangi stok produk jadi (`DIRECT`) atau bahan baku (`RECIPE`) sesuai `stock_mode` (tidak pernah keduanya bersamaan).
   - Catat ke `stock_movements`.
6. Catat arus kas masuk ke `cash_movements` (berdasarkan `is_simulation`).
7. Catat `audit_logs`.
8. Jika terjadi exception di langkah mana pun, SQLite otomatis melakukan **ROLLBACK** penuh.

### 4.2 Strategi Migrasi Non-Destruktif
- `onCreate`: membuat seluruh 21 tabel dan indeks di dalam transaksi serta menjalankan `DatabaseSeeder.seedDefaults`.
- `onUpgrade(db, oldVersion, newVersion)`: menjalankan daftar migrasi berurutan per versi (`v1 -> v2`, `v2 -> v3`, dst.) di dalam transaksi database.
- **Larangan keras**: dilarang menggunakan `DROP TABLE` pada tabel data pengguna saat upgrade skema. Penambahan kolom baru selalu menggunakan `ALTER TABLE ... ADD COLUMN` dengan nilai default yang aman atau tabel baru dengan migrasi data terukur.
