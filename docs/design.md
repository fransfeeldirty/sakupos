# Design & Technical Blueprint — Kafe Seporsi Mini POS & CMS

Dokumen ini adalah acuan teknis dan UI/UX untuk mengimplementasikan [PRD.md](./PRD.md) menggunakan **Flutter (`Dart`)** dengan arsitektur **Single Modular Monolith** yang bersih, sederhana, offline-first, dan mudah dirawat (*maintainable*).

---

## 1. Aturan Ketat Anti-Halusinasi (Engineering Guardrails)

> **WAJIB DIPATUHI SAAT EKSEKUSI KODE:**
> 1. **Satu Aplikasi Monolit:** 1 `pubspec.yaml`, 1 database SQLite (`AppDatabase`), tanpa multi-package monorepo (jangan pakai Melos), tanpa layer Clean Architecture berlebihan (jangan membuat `Entity` + `Model` + `DTO` + `UseCase` terpisah jika datanya identik).
> 2. **100% Offline:** Dilarang memanggil API eksternal, Firebase, Supabase, atau mengunduh font lewat HTTP. Bundle file `.ttf` **Poppins** secara lokal di `assets/fonts/`.
> 3. **Uang Wajib `int`:** Seluruh harga, subtotal, diskon nominal, total bayar, uang diterima, kembalian, dan pengeluaran **wajib bertipe `int`** (Rupiah penuh). Dilarang keras memakai `double` untuk kalkulasi uang.
> 4. **UI Bersih (No AI Slop):** Patuhi Design Tokens di Bagian 4. Dilarang memakai gradient mencolok, neon glow, kartu berlapis shadow tebal, teks marketing di layar kasir, atau ikon yang tidak perlu.
> 5. **Scope Lock:** Hanya bangun fitur yang tercantum di `PRD.md` (`FR-AUTH`, `FR-POS`, `FR-PAY`, `FR-CMS`). Jangan menambahkan fitur di luar scope (pajak, meja, split bill, cloud sync).
> 6. **PIN Unik & Ter-hash:** Karena login hanya pakai 6 digit PIN tanpa username, setiap PIN user aktif harus unik dan disimpan menggunakan SHA-256 + salt (`pin_hash` & `pin_salt`).

---

## 2. Locked Tech Stack & Dependencies

Target SDK terverifikasi di mesin ini: **Flutter `3.47.1` (stable)** / **Dart `3.13.1`**.

### `pubspec.yaml` Dependencies (Minimal & Matang)
- **Database Lokal (On-Device):**
  - `drift` + `drift_flutter` (SQLite native + WAL mode + reactive streams)
  - `path_provider` + `path` (lokasi file `.sqlite`, salinan gambar QRIS, export CSV)
- **State Management & Routing:**
  - `flutter_riverpod` (state reaktif sederhana berbasis `Notifier` / `StreamProvider`)
  - `go_router` (guard route berdasarkan role `staff` vs `admin`)
- **UI & Formatting:**
  - `font_awesome_flutter` (ikon Font Awesome 6 konsisten dengan desain Penpot)
  - `intl` (format `Rp 10.000` dan tanggal lokal Indonesia `id_ID`)
  - Font lokal **Poppins** (`Regular 400`, `Medium 500`, `SemiBold 600`, `Bold 700`) di `assets/fonts/`
- **Keamanan & File Utilitas:**
  - `crypto` (SHA-256 + salt untuk PIN)
  - `file_picker` (unggah gambar QRIS lokal & pilih file restore `.sqlite`)
  - `share_plus` (ekspor/bagikan file backup `.sqlite` dan laporan `.csv`)
- **Dev Dependencies:**
  - `drift_dev`, `build_runner`, `flutter_lints`, `flutter_test`

---

## 3. Arsitektur Modular Monolith (Source Code Structure)

Seluruh kode berada dalam **satu aplikasi Flutter monolit** dengan batas tanggung jawab yang jelas dan dangkal (**3 lapisan saja: `core` → `data` → `features`**):

```text
seporsi_mini_pos/
├── PRD.md
├── design.md
├── pubspec.yaml
├── assets/
│   ├── fonts/
│   │   ├── Poppins-Regular.ttf
│   │   ├── Poppins-Medium.ttf
│   │   ├── Poppins-SemiBold.ttf
│   │   └── Poppins-Bold.ttf
│   └── images/
│       └── qris_placeholder.png
├── lib/
│   ├── main.dart                         # Bootstrap ProviderScope + AppDatabase + locale id_ID
│   ├── app.dart                          # MaterialApp.router + AppTheme + GoRouter role guard
│   ├── core/
│   │   ├── theme/
│   │   │   ├── app_colors.dart           # Exact hex tokens dari Penpot
│   │   │   ├── app_text_styles.dart      # Skala Poppins + tabularFigures
│   │   │   └── app_theme.dart            # ThemeData global (clean hairline borders, radius)
│   │   ├── utils/
│   │   │   ├── currency_formatter.dart   # formatRupiah(int) -> "Rp 10.000"
│   │   │   ├── date_formatter.dart       # formatTanggalId / formatWaktu
│   │   │   └── pin_hasher.dart           # hashPin(pin, salt) & verifyPin
│   │   └── widgets/
│   │       ├── seporsi_logo.dart         # Brand mark + wordmark
│   │       ├── touch_button.dart         # Button standar >= 44px
│   │       ├── order_type_toggle.dart    # Dine In | Online segmented control
│   │       ├── status_pill.dart          # Tag/badge bersih
│   │       └── confirm_dialog.dart       # Dialog konfirmasi standar
│   ├── data/
│   │   ├── db/
│   │   │   ├── app_database.dart         # Drift @DriftDatabase (1 file utama + WAL + seed)
│   │   │   ├── tables.dart               # Semua definisi tabel Drift di 1 tempat
│   │   │   └── seed_data.dart            # Seed awal (Rina Admin, Budi Staff, menu, bundling, diskon)
│   │   └── repositories/
│   │       ├── auth_repository.dart      # Login PIN, CRUD user, validasi unik & admin terakhir
│   │       ├── catalog_repository.dart   # CRUD kategori, menu, bundling + hitung stok bundling
│   │       ├── discount_repository.dart  # CRUD diskon & filter akses role
│   │       ├── pos_repository.dart       # Transaksi checkout atomik (ACID)
│   │       ├── finance_repository.dart   # CRUD pengeluaran + query laporan & breakdown
│   │       └── backup_repository.dart    # Backup/restore .sqlite, simpan QRIS, export CSV
│   └── features/
│       ├── auth/
│       │   ├── auth_controller.dart      # ActiveSession (userId, name, role) + failed attempts
│       │   └── pin_lock_screen.dart      # FR-AUTH-01..03
│       ├── pos/
│       │   ├── pos_controller.dart       # Mode DineIn/Online, CartState, DiscountState, validasi stok
│       │   ├── pos_screen.dart           # FR-POS-01..06 (Split 65/35 landscape, adaptif portrait)
│       │   └── widgets/
│       │       ├── pos_top_bar.dart
│       │       ├── catalog_panel.dart    # Search, CategoryFilterBar, Product & Bundle Grid
│       │       ├── product_card.dart
│       │       ├── cart_panel.dart       # List item, DiscountControl, Totals, Cash & QRIS CTA
│       │       ├── cash_payment_modal.dart   # FR-PAY-01
│       │       └── qris_payment_modal.dart   # FR-PAY-02
│       └── cms/
│           ├── cms_shell.dart            # Sidebar tetap 236px + tombol Kembali ke Kasir
│           ├── menu_page.dart            # FR-CMS-01 (Tabel Dual Pricing + FormDrawer)
│           ├── bundling_page.dart        # FR-CMS-02 (Daftar Paket + Bundle Editor)
│           ├── discounts_page.dart       # FR-CMS-03 (Aturan % & Rp + toggle aktif)
│           ├── expenses_page.dart        # FR-CMS-04 (Summary + Tabel + Form cepat)
│           ├── reports_page.dart         # FR-CMS-05 (KPI + Breakdown Cash/QRIS & DineIn/Online + Ledger)
│           └── users_page.dart           # FR-CMS-06 & FR-CMS-07 (User & PIN + QRIS & Backup)
└── test/
    ├── core/pin_hasher_test.dart
    ├── data/pos_checkout_test.dart       # Uji ACID potong stok tunggal & komponen bundling
    ├── data/discount_validation_test.dart
    ├── data/finance_report_test.dart
    └── features/pin_lock_widget_test.dart
```

### Prinsip Aliran Data (Sederhana & Terprediksi)
```text
UI Screen / Widget  ──(watch)──▶  Riverpod Controller / StreamProvider
        │                                       │
   (user action)                           (call method)
        ▼                                       ▼
Controller Method  ──────────────▶  Repository  ──▶  AppDatabase (SQLite WAL)
```
- **Tidak ada cache manual yang bisa basi:** Katalog, stok, bundling, diskon, pengeluaran, laporan, dan user memakai `Stream` langsung dari Drift (`watch()`). Begitu checkout atau edit CMS terjadi, seluruh layar otomatis sinkron.

---

## 4. Design System & Tokens (Sinkron Penpot)

Mengacu langsung pada halaman **`01 · Design System & Components`** di Penpot:

### A. `AppColors`
| Konstanta | Hex | Fungsi |
| --- | --- | --- |
| `brandPrimary` | `0xFF2D1B12` | Espresso — brand, nav aktif, tab aktif, total bayar |
| `brandAccent` | `0xFFB85023` | Terracotta — tombol simpan/tambah, border kartu bundling |
| `brandAccentSoft` | `0xFFFBF0EA` | Latar lembut badge admin, row terpilih, tombol `+` |
| `bgCanvas` | `0xFFF6F5F2` | Background utama aplikasi |
| `surface` | `0xFFFFFFFF` | Kartu, panel keranjang, modal, sidebar, tabel |
| `surfaceSubtle` | `0xFFF1EFEA` | Track toggle, tombol sekunder halus, chip non-aktif |
| `surfaceHover` | `0xFFFAF9F7` | Header tabel, fill input |
| `border` | `0xFFE5E2DC` | Border hairline 1px |
| `borderStrong` | `0xFFD2CEC6` | Border tombol outline & input |
| `textPrimary` | `0xFF1A1715` | Teks utama |
| `textSecondary` | `0xFF645E59` | Label, subjudul, deskripsi |
| `textMuted` | `0xFF968F89` | Placeholder, caption, stok normal |
| `online` | `0xFF0D6E6E` | Aksen mode Online & harga Online |
| `onlineSoft` | `0xFFE9F6F5` | Banner & tag mode Online |
| `success` / `successSoft` | `0xFF18794E` / `0xFFEBF7F1` | Cash, kembalian, diskon aktif, pemasukan |
| `warning` / `warningSoft` | `0xFFA65F00` / `0xFFFEF5E7` | Stok menipis (`1–3`) |
| `danger` / `dangerSoft` | `0xFFC62F2F` / `0xFFFDECEC` | Stok habis (`0`), error PIN, diskon invalid, pengeluaran |
| `info` / `infoSoft` | `0xFF1D58C7` / `0xFFEDF3FE` | Pembayaran QRIS & badge persentase |

### B. Tipografi & Ikon
- **Font Family:** `Poppins` (bundled lokal, **wajib aktifkan `fontFeatures: [FontFeature.tabularFigures()]`** pada seluruh angka harga, stok, dan laporan).
- **Ikon:** `FontAwesomeIcons` (`mugHot`, `lock`, `magnifyingGlass`, `plus`, `minus`, `trash`, `moneyBillWave`, `qrcode`, `sliders`, `store`, `bagShopping`, `tag`, `boxOpen`, `layerGroup`, `receipt`, `chartLine`, `users`, `user`, `arrowLeft`, `deleteLeft`, `check`, `xmark`, `circleExclamation`, `pen`, `calendar`, `percent`).

### C. Responsivitas Tablet (`768px–1280px+`)
- **Landscape (`width >= 1024px`, default `1280×800`):**
  - `POSScreen`: Split view `Expanded(flex: 65)` Katalog (grid 3 kolom) + `SizedBox(width: 440)` Panel Keranjang kanan.
  - `CMSShell`: Sidebar permanen `236px` di kiri + konten utama di kanan.
- **Portrait / Compact Tablet (`width < 1024px`):**
  - `POSScreen`: Katalog grid 2–3 kolom penuh + bottom bar ringkasan keranjang yang membuka *Slide-over Cart Sheet*.
  - `CMSShell`: Sidebar berubah menjadi `Drawer` atau `NavigationRail` agar tabel tetap lega.

---

## 5. Skema Database Lokal (SQLite — Drift)

Semua tabel didefinisikan di `lib/data/db/tables.dart` dan dibuka dengan:
```sql
PRAGMA foreign_keys = ON;
PRAGMA journal_mode = WAL;
```

### Tabel Inti
1. **`users`**: `id`, `name`, `role ('staff'|'admin')`, `pin_hash`, `pin_salt`, `is_active`, `created_at`
2. **`categories`**: `id`, `name UNIQUE`, `sort_order`, `is_active`
3. **`products`**: `id`, `category_id FK`, `name`, `description`, `price_dine_in INT`, `price_online INT`, `stock INT`, `is_active`, `updated_at`
4. **`bundles`**: `id`, `name`, `price_dine_in INT`, `price_online INT`, `is_active`, `updated_at`
5. **`bundle_items`**: `id`, `bundle_id FK (CASCADE)`, `product_id FK`, `qty INT`
6. **`discounts`**: `id`, `name`, `type ('percent'|'fixed')`, `value INT`, `allow_staff INT`, `is_active`
7. **`transactions`**: `id`, `invoice_no UNIQUE`, `user_id FK`, `cashier_name`, `order_type ('dine_in'|'online')`, `payment_method ('cash'|'qris')`, `subtotal INT`, `discount_id FK NULL`, `discount_type ('percent'|'fixed'|'none')`, `discount_value INT`, `discount_amount INT`, `total_amount INT`, `cash_received INT`, `change_amount INT`, `created_at`
8. **`transaction_items`**: `id`, `transaction_id FK (CASCADE)`, `item_type ('product'|'bundle')`, `ref_id INT`, `item_name`, `unit_price INT`, `qty INT`, `line_total INT`
9. **`expenses`**: `id`, `user_id FK`, `expense_date ('YYYY-MM-DD')`, `category`, `amount INT`, `note`, `created_at`
10. **`app_settings`**: `key PK`, `value` (menyimpan path lokal gambar QRIS, nama toko, NMID, prefix invoice)

### Alur Transaksi Atomik Checkout (`pos_repository.dart`)
```text
BEGIN TRANSACTION (Drift db.transaction)
  1. Hitung total kebutuhan stok per product_id dari gabungan item produk tunggal + komponen semua item bundling di keranjang.
  2. Query products WHERE id IN (...) dan pastikan untuk setiap produk: product.stock >= required_qty. Jika ada yang kurang -> THROW InsufficientStockException (ROLLBACK).
  3. Generate invoice_no harian (INV-YYYYMMDD-NNN).
  4. Insert ke tabel transactions.
  5. Batch insert ke tabel transaction_items (snapshot nama & harga saat ini).
  6. Update products SET stock = stock - required_qty untuk setiap product_id terkait.
COMMIT
```
> **Kenapa ini penting:** Jika keranjang berisi `1× Choco Muffin` DAN `1× Paket Hemat Pagi (1× Choco Muffin + 1× Americano)`, sistem menghitung kebutuhan total `Choco Muffin = 2` sebelum commit, sehingga stok tidak pernah minus dan tidak pernah terpotong separuh.

---

## 6. Mapping Layar ke Requirement

| Layar / File | Requirement | Fokus Utama |
| --- | --- | --- |
| `pin_lock_screen.dart` | `FR-AUTH-01..03` | Kartu terpusat `440px`, 6 slot PIN, numpad `64px`, state error & cooldown 30s |
| `pos_screen.dart` | `FR-POS-01..06` | Top Bar role-aware, toggle Dine In/Online, grid 3 kolom, keranjang + diskon `Rp`/`%` |
| `cash_payment_modal.dart` | `FR-PAY-01`, `FR-PAY-03` | Split 2 kolom: total, quick chips, kembalian + numpad sentuh |
| `qris_payment_modal.dart` | `FR-PAY-02`, `FR-PAY-03` | Total tagihan, gambar QR lokal, tombol konfirmasi diterima |
| `cms_shell.dart` | `FR-CMS` | Guard role `admin`, sidebar `236px` 6 modul + tombol Kembali ke Kasir |
| `menu_page.dart` | `FR-CMS-01` | Tab kategori, tabel dual pricing, `FormDrawer` edit/tambah |
| `bundling_page.dart` | `FR-CMS-02` | Daftar paket + info hemat + editor komponen & dual pricing |
| `discounts_page.dart` | `FR-CMS-03` | Tabel aturan `%`/`Rp`, izin Staff/Admin, toggle aktif |
| `expenses_page.dart` | `FR-CMS-04` | 2 KPI pengeluaran + log tabel + form catat cepat |
| `reports_page.dart` | `FR-CMS-05` | Filter periode, 3 KPI, breakdown Cash/QRIS & DineIn/Online, ledger, export CSV |
| `users_page.dart` | `FR-CMS-06..07` | Tabel user + editor role & PIN 6 digit + pengaturan QRIS & backup `.sqlite` |

---

## 7. Rencana Eksekusi Bertahap & Kriteria Selesai

Setiap fase wajib lulus `flutter analyze` (0 error/warning) dan `flutter test` sebelum lanjut ke fase berikutnya:

1. **Fase 1 — Fondasi Monolit, DB Lokal, & Auth**
   - `flutter create`, konfigurasi `pubspec.yaml`, bundle font **Poppins** & `font_awesome_flutter`.
   - Implementasi `AppTheme`, `AppColors`, `AppDatabase` (Drift + WAL + `seed_data.dart`), `pin_hasher.dart`, dan `PINLockScreen` + unit test hash & login PIN.
2. **Fase 2 — POS Core & Pembayaran Atomik**
   - Implementasi `CatalogRepository`, `PosRepository` (checkout ACID), `PosController`, `POSScreen` (Dine In & Online, Cart, `DiscountControl`), `CashPaymentModal`, `QrisPaymentModal` + unit test checkout stok bundling & validasi diskon.
3. **Fase 3 — 6 Modul CMS Admin**
   - Implementasi `CMSShell` + role guard, `menu_page`, `bundling_page`, `discounts_page`, `expenses_page`, `reports_page`, dan `users_page` + unit test agregasi laporan keuangan & proteksi admin terakhir.
4. **Fase 4 — Backup/Restore Lokal & QA Offline**
   - Implementasi upload gambar QRIS lokal, export CSV, backup/restore `.sqlite`, verifikasi tampilan landscape `1280×800` & portrait `768px`, lalu build release APK / Windows executable.
