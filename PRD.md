# Product Requirements Document (PRD) — Kafe Seporsi Mini POS & CMS

| Metadata | Detail |
| --- | --- |
| **Nama Produk** | Kafe Seporsi — Mini POS & CMS |
| **Versi Dokumen** | 1.0 (Locked Baseline) |
| **Target Perangkat** | Tablet (`768px–1280px+`, utama *landscape* `1280×800`, responsif *portrait*) |
| **Platform & Stack** | Flutter (`Dart`) — **Single Modular Monolith** |
| **Mode Operasi** | **100% Offline** (Database SQLite lokal tersimpan di perangkat) |
| **Dokumen Pendamping** | [`design.md`](./design.md) (Arsitektur Monolit, Design Tokens, Skema SQLite, & Blueprint UI) |

---

## 1. Tujuan & Masalah yang Diselesaikan

Kafe Seporsi membutuhkan aplikasi kasir (**Mini POS**) dan pengelolaan operasional (**CMS**) di tablet yang:
1. **Cepat disentuh & minim ketikan** saat jam ramai.
2. **Berjalan 100% offline** tanpa bergantung koneksi internet maupun server cloud.
3. **Memisahkan hak akses secara tegas** antara **Staff** (kasir harian) dan **System Administrator** (pengelola menu, bundling, diskon, pengeluaran, laporan, dan user).
4. **Mendukung kebutuhan riil kafe:** Dual Pricing (`Dine In` vs `Online`), Menu Bundling (contoh: *Choco Muffin + Americano = Rp 10.000*), Diskon dua tipe (`Rp` dan `%`), pembayaran `Cash` & `QRIS`, serta pencatatan pengeluaran & laporan selisih bersih.

---

## 2. Batasan Ruang Lingkup (Anti-Hallucination Scope Lock)

> **ATURAN KETAT UNTUK EKSEKUSI / AI CODING AGENT:**
> Hanya implementasikan fitur yang tercantum di bagian **IN SCOPE**. **DILARANG** menambahkan fitur dari bagian **OUT OF SCOPE** kecuali diminta secara eksplisit oleh pemilik proyek.

### A. IN SCOPE (Wajib Dibangun)
- Autentikasi offline berbasis **PIN 6 digit** untuk 2 role (`Staff`, `System Administrator`).
- Layar Kasir (`POSScreen`) split-view: pencarian, filter kategori, dual pricing (`Dine In` / `Online`), katalog produk & bundling, stok real-time, keranjang, diskon (`Rp` / `%`), checkout `Cash` & `QRIS`.
- Modal Pembayaran `Cash` (quick-cash chips, numpad, hitung kembalian otomatis) dan `QRIS` (tampil gambar QR lokal merchant + konfirmasi diterima).
- Area CMS khusus **System Administrator** dengan 6 modul:
  1. Kategori & Menu (CRUD + stok + dual pricing)
  2. Menu Bundling (CRUD paket + komponen menu & qty + dual pricing)
  3. Diskon (CRUD aturan `%` dan `Rp` + izin akses Staff + status aktif)
  4. Pengeluaran (catat biaya operasional + riwayat + ringkasan)
  5. Laporan Keuangan (pemasukan, pengeluaran, selisih bersih, breakdown Cash/QRIS & Dine In/Online, filter tanggal)
  6. User & PIN (CRUD Staff/Admin, set/reset PIN 6 digit, aktif/nonaktif akun)
- Backup & Restore database lokal (`.sqlite`) + Export laporan `.csv` (di dalam CMS).

### B. OUT OF SCOPE (DILARANG Ditambahkan di Versi 1.0)
- Backend server, REST API, GraphQL, Firebase, Supabase, atau cloud sync.
- Multi-cabang / multi-outlet.
- Manajemen meja (*table map*), *open bill* / *hold order*, *split bill*, atau integrasi dapur (*KDS*).
- Pajak (PB1/PPN) dan *service charge* (harga yang diinput adalah harga final nett).
- Integrasi API payment gateway QRIS dinamis (QRIS v1.0 bersifat statis offline dengan konfirmasi manual kasir).
- Sistem member/loyalty point, voucher kode unik, atau absensi karyawan.
- Integrasi langsung API GoFood/GrabFood/ShopeeFood (mode `Online` adalah pencatatan kasir dengan tarif harga Online).

---

## 3. Role & Matriks Hak Akses

| Fitur / Modul | Staff | System Administrator |
| --- | :---: | :---: |
| Login / Lock / Ganti User (PIN 6 Digit) | Ya | Ya |
| Layar Kasir (`POSScreen`) — `Dine In` & `Online` | Ya | Ya |
| Pembayaran `Cash` & `QRIS` | Ya | Ya |
| Terapkan Diskon bertanda `allow_staff = true` | Ya | Ya |
| Terapkan Diskon khusus Admin (`allow_staff = false`) & Custom | Tidak | Ya |
| Tombol & Area CMS (6 Modul) | **Tersembunyi & Diblokir** | Ya |
| Backup / Restore DB & Export CSV | Tidak | Ya |

---

## 4. Kebutuhan Fungsional & Acceptance Criteria

### 4.1 Autentikasi PIN (`FR-AUTH`)

- **`FR-AUTH-01` — Login PIN 6 Digit**
  - Pengguna memasukkan 6 digit angka melalui numpad layar sentuh (`0–9`, `Hapus`, `Backspace`).
  - **Acceptance Criteria:**
    - *Given* pengguna berada di `PINLockScreen`, *when* 6 digit PIN valid dimasukkan, *then* sistem otomatis memverifikasi hash PIN terhadap SQLite lokal dan membuka `POSScreen` dengan sesi user & role yang sesuai.
    - *Given* 6 digit PIN tidak cocok atau akun berstatus nonaktif, *when* verifikasi gagal, *then* slot PIN berubah merah, tampil pesan `"PIN salah. Periksa kembali 6 digit PIN Anda."`, dan input PIN di-reset otomatis.
- **`FR-AUTH-02` — Proteksi Salah PIN**
  - *Given* gagal login 5 kali berturut-turut, *then* numpad dikunci sementara selama 30 detik dengan hitung mundur.
- **`FR-AUTH-03` — Ganti User / Lock**
  - Tombol `Ganti User` pada Top Bar kasir mengakhiri sesi aktif dan kembali ke `PINLockScreen`. Jika keranjang belum kosong, tampilkan dialog konfirmasi sebelum mengunci.

---

### 4.2 Layar Kasir Utama (`FR-POS`)

- **`FR-POS-01` — Top Bar & Role Awareness**
  - Menampilkan logo **Seporsi**, nama & role user aktif, `OrderTypeToggle` (`Dine In` | `Online`), tombol `CMS` (**hanya dirender jika role = `admin`**), dan tombol `Ganti User`.
- **`FR-POS-02` — Dual Pricing (`Dine In` vs `Online`)**
  - Mengubah toggle `Dine In` ↔ `Online` langsung mengganti seluruh harga pada kartu produk/bundling dan menampilkan banner tipis `"Mode Online aktif — menampilkan tarif harga Online"` saat `Online` aktif.
  - *Given* keranjang sudah berisi item, *when* kasir mengganti mode pesanan, *then* harga satuan dan subtotal seluruh item di keranjang otomatis dihitung ulang sesuai mode baru.
- **`FR-POS-03` — Katalog, Pencarian, & Filter Kategori**
  - Filter pill kategori: `Semua`, seluruh kategori aktif (contoh: `Kue`, `Minuman`), dan `Bundling`.
  - Pencarian *real-time* (case-insensitive) berdasarkan nama item dan deskripsi.
- **`FR-POS-04` — Tampilan Status Stok**
  - `stok > 3`: label netral `Stok N`.
  - `1 <= stok <= 3`: label peringatan amber `Sisa N`.
  - `stok == 0`: label merah `Habis`, kartu redup (`opacity 0.55`), dan tidak dapat ditambahkan ke keranjang.
  - Stok efektif **Bundling** dihitung dinamis:
    $$\text{stok\_bundling} = \min_{i} \left\lfloor \frac{\text{stok\_komponen}_i}{\text{qty\_komponen}_i} \right\rfloor$$
- **`FR-POS-05` — Manajemen Keranjang**
  - Mengetuk kartu produk/bundling menambah qty `+1` di keranjang.
  - Kasir dapat mengubah qty (`-` / `+`), menghapus item, atau menekan `Kosongkan`.
  - Sistem **melarang** qty melebihi stok tersedia (termasuk gabungan pemakaian stok yang sama antara item satuan dan item di dalam bundling di keranjang yang sama!).
- **`FR-POS-06` — Diskon Transaksi (`Rp` & `%`)**
  - Kasir dapat memilih preset diskon aktif dari CMS (sesuai hak akses role) atau (khusus Admin) input manual dengan mode switcher `Rp` | `%`.
  - **Rumus perhitungan (semua integer Rupiah):**
    - Mode `%`: `discount_amount = (subtotal * value) ~/ 100` (pembulatan ke bawah / integer division).
    - Mode `Rp`: `discount_amount = value`.
    - `total_amount = subtotal - discount_amount`.
  - **Validasi:**
    - Mode `%`: nilai wajib `0 <= value <= 100`.
    - Mode `Rp`: jika `value > subtotal`, tampilkan state error merah (`> Subtotal`) dan **nonaktifkan tombol `Cash` & `QRIS`** sampai diperbaiki.

---

### 4.3 Pembayaran (`FR-PAY`)

- **`FR-PAY-01` — Modal Pembayaran Cash (Tunai)**
  - Menampilkan `Total Tagihan`, input `Uang Diterima`, *quick-cash chips* (`Uang Pas`, `Rp 20.000`, `Rp 50.000`, `Rp 100.000`), numpad sentuh (`0–9`, `000`, `Backspace`), dan `Kembalian = cash_received - total_amount`.
  - Tombol `Konfirmasi & Selesai` hanya aktif jika `cash_received >= total_amount`.
- **`FR-PAY-02` — Modal Pembayaran QRIS**
  - Menampilkan `Total Tagihan`, nomor nota, gambar QR merchant statis dari penyimpanan lokal perangkat (atau placeholder instruksi jika Admin belum mengunggah gambar QR di pengaturan), tombol `Batal` dan `Pembayaran Diterima`.
- **`FR-PAY-03` — Checkout Atomik (ACID SQLite)**
  - Saat pembayaran dikonfirmasi (`Cash` atau `QRIS`), dalam **1 transaksi database atomik**:
    1. Validasi ulang ketersediaan stok seluruh item & komponen bundling.
    2. Simpan header ke `transactions` dengan nomor nota unik `INV-YYYYMMDD-NNN`.
    3. Simpan detail snapshot item ke `transaction_items`.
    4. Kurangi `products.stock` untuk setiap produk tunggal dan setiap komponen produk dalam bundling (`qty_transaksi * qty_komponen`).
  - Setelah commit sukses: tampilkan notifikasi sukses singkat (ringkasan total & kembalian), kosongkan keranjang, reset diskon, dan kembalikan layar siap transaksi berikutnya.

---

### 4.4 Modul CMS — Khusus System Administrator (`FR-CMS`)

- **`FR-CMS-01` — Kategori & Menu**
  - CRUD kategori (tambah, ubah nama, nonaktifkan). Kategori yang masih memiliki produk aktif tidak boleh dihapus permanen (gunakan nonaktif atau pindahkan produk lebih dulu).
  - CRUD menu via tabel + `FormDrawer`: Nama, Kategori, Deskripsi singkat, Stok (`>= 0`), `Harga Dine In` (`int >= 0`), `Harga Online` (`int >= 0`), Status Aktif.
- **`FR-CMS-02` — Menu Bundling**
  - CRUD paket bundling: Nama paket, minimal 1 komponen menu beserta `qty >= 1`, `Harga Dine In`, `Harga Online`, Status Aktif.
  - Menampilkan otomatis total harga normal komponen dan nominal penghematan (`Hemat Rp X`).
- **`FR-CMS-03` — Diskon**
  - CRUD aturan diskon: Nama aturan, Tipe (`Persentase %` / `Nominal Rp`), Nilai, Izin Akses (`Staff & Admin` / `Admin Saja`), Toggle Aktif/Nonaktif.
- **`FR-CMS-04` — Pengeluaran**
  - Catat pengeluaran operasional: Tanggal (`YYYY-MM-DD`), Kategori Biaya (`Bahan Baku`, `Packaging`, `Operasional`, `Lainnya`), Nominal (`int > 0`), Catatan.
  - Menampilkan ringkasan pengeluaran hari ini & bulan ini serta daftar riwayat pengeluaran (dengan opsi edit/hapus).
- **`FR-CMS-05` — Laporan Keuangan**
  - Filter periode: `Hari Ini`, `7 Hari Terakhir`, `Bulan Ini`, serta *Custom Date Range*.
  - 3 KPI utama:
    - `Total Pemasukan = SUM(transactions.total_amount)` pada periode.
    - `Total Pengeluaran = SUM(expenses.amount)` pada periode.
    - `Selisih Bersih = Total Pemasukan - Total Pengeluaran`.
  - Breakdown proporsi (`Rp` & `%`):
    - **Metode Pembayaran:** `Cash` vs `QRIS`.
    - **Tipe Pesanan:** `Dine In` vs `Online`.
  - Tabel riwayat transaksi terbaru (Waktu, No. Nota, Kasir, Tipe, Metode, Diskon, Total) + detail isi nota saat diketuk.
  - Tombol **Export CSV** laporan periode aktif ke storage lokal perangkat.
- **`FR-CMS-06` — User & PIN**
  - CRUD user: Nama Lengkap, Role (`Staff` / `System Admin`), PIN 6 digit (tersimpan sebagai hash + salt, ditampilkan masked `••••••`), Toggle Aktif/Nonaktif.
  - **Guard Wajib:**
    - PIN harus unik antar user aktif (karena login hanya menggunakan PIN tanpa pilih username!).
    - Tidak boleh menonaktifkan atau mengubah role akun `System Admin` aktif terakhir.
- **`FR-CMS-07` — Pengaturan QRIS & Backup Lokal**
  - Admin dapat mengunggah gambar QRIS merchant dari galeri perangkat (disalin ke direktori lokal aplikasi), melakukan **Backup Database (`.sqlite`)**, dan **Restore Database** (dengan konfirmasi & restart state).

---

## 5. Data Awal (Seed Data Default)

Saat aplikasi pertama kali dijalankan pada perangkat kosong, database lokal otomatis di-seed dengan data awal berikut agar langsung bisa diuji:
- **Users:**
  - `Rina` (`admin`, PIN: `123456`, aktif)
  - `Budi` (`staff`, PIN: `654321`, aktif)
- **Kategori:** `Kue`, `Minuman`
- **Menu Contoh:**
  - `Choco Muffin` (`Kue`, Stok `10`, Dine In `12000`, Online `15000`)
  - `Americano Iced` (`Minuman`, Stok `18`, Dine In `14000`, Online `18000`)
  - `Kopi Susu Seporsi` (`Minuman`, Stok `24`, Dine In `18000`, Online `22000`)
  - `Croissant Butter` (`Kue`, Stok `6`, Dine In `16000`, Online `20000`)
  - `Matcha Latte` (`Minuman`, Stok `12`, Dine In `22000`, Online `26000`)
  - `Brownies Fudge` (`Kue`, Stok `2`, Dine In `15000`, Online `18000`)
  - `Tiramisu Slice` (`Kue`, Stok `0`, Dine In `24000`, Online `28000`)
- **Bundling Contoh:**
  - `Paket Hemat Pagi` (`1× Choco Muffin` + `1× Americano Iced`, Dine In `10000`, Online `13000`)
  - `Paket Kopi Sore` (`1× Croissant Butter` + `1× Kopi Susu Seporsi`, Dine In `25000`, Online `29000`)
- **Diskon Contoh:**
  - `Promo Pagi` (`percent`, `10`, `allow_staff = true`)
  - `Diskon Member` (`fixed`, `5000`, `allow_staff = true`)
  - `Diskon Karyawan` (`percent`, `20`, `allow_staff = false`)

---

## 6. Kebutuhan Non-Fungsional (NFR)

1. **Offline Reliability:** Aplikasi harus berfungsi 100% dalam mode pesawat (*Airplane Mode*), termasuk font **Poppins**, ikon **Font Awesome**, dan gambar QRIS.
2. **Data Integrity:** Menggunakan SQLite `PRAGMA foreign_keys = ON` dan `PRAGMA journal_mode = WAL`. Seluruh nominal uang wajib `int` (Rupiah penuh, tanpa `double`).
3. **Responsivitas Sentuh:** Pencarian & interaksi keranjang merespons `< 100ms`; target sentuh tombol minimal `44px × 44px`.
4. **Maintainability (Monolit):** Satu project Flutter tunggal, struktur folder dangkal & mudah ditelusuri, tanpa abstraksi kosong atau split multi-repo/package.
5. **Verifikasi Otomatis:** Setiap aturan bisnis kritis (hash & validasi PIN, stok bundling, validasi diskon, checkout atomik, agregasi laporan) wajib memiliki unit test yang lulus sebelum rilis.
