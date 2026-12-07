# Product Requirements Document (PRD): Offline Preview Bill & Custom Logo via CMS

| Metadata | Detail |
| --- | --- |
| **Produk** | SakuPOS (Mini POS & CMS Offline untuk UMKM) |
| **Fitur** | Preview Bill (Struk Digital Offline) & Pengaturan Logo/Template Bill via CMS |
| **Target Rilis** | `v1.1.0` |
| **Platform** | Web (Chrome), Android Tablet, Windows Desktop |
| **Mode Operasi** | **100% Offline** (SQLite lokal via Drift + penyimpanan file/data-URI lokal, tanpa internet) |
| **Acuan Arsitektur** | [PRD.md](./PRD.md) dan [design.md](./design.md) |

---

## 1. Latar Belakang & Tujuan

SakuPOS berjalan **100% offline** untuk UMKM (kedai kopi, warung makan, bakery). Saat ini:
- Admin sudah dapat mengunggah logo toko, nama toko, tagline, dan prefix nota di menu `CMS -> Pengaturan -> Identitas & Branding`.
- Namun setelah transaksi selesai (Cash atau QRIS), kasir hanya melihat Snackbar ringkas dan modal detail nota internal. **Belum ada tampilan Preview Bill (struk) yang siap ditunjukkan ke pelanggan, disimpan sebagai gambar (`.png`), atau dibagikan secara offline**, dan **belum ada pengaturan isi struk (alamat, telepon, footer, tampilkan logo, live preview)** di CMS.

**Tujuan Fitur:**
1. Menyediakan **Preview Bill (Struk Offline)** berformat kertas struk (`58mm` atau `80mm`) yang rapi, kontras tinggi, dan menampilkan **Logo Toko yang bisa diupdate kapan saja lewat CMS**.
2. Memungkinkan kasir membuka Preview Bill **langsung setelah pembayaran selesai** (1-tap dari Snackbar atau otomatis jika diaktifkan Admin) maupun **dari Riwayat Nota / Laporan**.
3. Memungkinkan ekspor struk menjadi file gambar **PNG 100% offline** (menggunakan `RepaintBoundary` bawaan Flutter tanpa tambahan package berat) agar mudah disimpan/dibagikan ke pelanggan (WhatsApp/galeri/download Chrome).
4. Memperkuat keamanan upload logo (validasi magic bytes gambar, batas ukuran maks 2 MB, dan proteksi path saat hapus file lama).

---

## 2. Batasan Ruang Lingkup (Scope Lock)

### A. IN SCOPE (Dibangun di Rilis Ini)
- Pengaturan **Template Struk & Preview Bill** di CMS (`CMS -> Pengaturan`) dengan **Live Preview Bill** secara real-time di samping form:
  - **Logo pada Struk** bersifat *read-only* di modal Atur Bill dan otomatis mengikuti logo toko yang diunggah melalui menu **Identitas & Branding Aplikasi** (PNG/JPG/WebP maks 2 MB).
  - Toggle **Tampilkan Logo di Bill** (`bill_show_logo`, default `true`).
  - Input opsional **Alamat Toko** (`store_address`, maks 160 karakter).
  - Input opsional **No. Telepon / WhatsApp Toko** (`store_phone`, maks 32 karakter).
  - Input opsional **Catatan Footer Struk** (`receipt_footer`, default `"Terima kasih atas kunjungan Anda!"`, maks 160 karakter).
  - Pilihan **Ukuran Preview Struk**: `58mm` (kompak, `300px`) atau `80mm` (lebar, `360px`, default `58mm`).
  - Toggle **Buka Preview Bill Otomatis Setelah Checkout** (`bill_auto_preview`, default `false` agar tidak memperlambat jam ramai, bisa diaktifkan oleh owner).
- Komponen tunggal **`ReceiptBillView`** (pure Flutter widget) yang menampilkan struk bersih:
  - Header: Logo toko (jika aktif & tersedia; fallback ke monogram jika custom brand tanpa logo, atau logo SakuPOS jika default), Nama Toko, Tagline (opsional), Alamat, No. Telepon.
  - Info Nota: Nomor Nota, Tanggal & Jam (`id_ID`), Nama Kasir, Tipe Pesanan (`Dine In` / `Online`), Metode Pembayaran (`Cash` / `QRIS`), serta stempel **`VOID`** bila nota dibatalkan.
  - Daftar Item: Nama item/paket, `harga satuan x qty`, dan subtotal baris (`tabularFigures`).
  - Ringkasan Pembayaran: Subtotal, Diskon (hanya tampil jika `> 0`), Total Bayar (tebal), serta Uang Diterima & Kembalian (khusus `Cash`).
  - Footer: Pesan footer dari CMS + info Void (jika status `voided`).
- Modal **`BillPreviewModal`** dengan aksi:
  - **Simpan / Bagikan Struk (PNG)** 100% offline (di Web/Chrome mengunduh/share file `bill_<invoiceNo>.png`; di Windows membuka Save Dialog; di Android membuka Share Sheet).
  - **Tutup** (juga bisa ditutup dengan tombol keyboard `Escape`).
- Integrasi ke 3 titik akses:
  1. **CMS Pengaturan:** Live preview saat Admin mengedit logo & template struk.
  2. **POS Setelah Checkout (`PosScreen`):** Tombol aksi `"Lihat Bill"` pada Snackbar sukses + dukungan auto-open jika `bill_auto_preview = true`.
  3. **Detail Transaksi (`TransactionDetailModal`):** Tombol `"Preview Bill"` pada riwayat nota hari ini (POS) dan laporan keuangan (CMS).

### B. OUT OF SCOPE (Tidak Masuk Rilis Ini)
- Integrasi hardware printer Bluetooth ESC/POS atau USB thermal (masuk fase terpisah agar tidak menambah native plugin & permission Bluetooth di PR ini).
- Kirim struk otomatis via WhatsApp Cloud API / Email SMTP / Server Cloud.
- Pajak (PB1/PPN), service charge, atau split bill.
- Migrasi skema tabel baru di SQLite (semua konfigurasi disimpan di tabel `app_settings` yang sudah ada).

---

## 3. Role & Matriks Hak Akses

| Fitur | Staff (Kasir) | System Administrator |
| --- | :---: | :---: |
| Melihat Preview Bill setelah checkout | Ya | Ya |
| Melihat Preview Bill dari Riwayat Hari Ini | Ya | Ya |
| Simpan / Bagikan Struk sebagai PNG offline | Ya | Ya |
| Melihat Preview Bill dari Laporan Keuangan CMS | Tidak | Ya |
| Mengunggah / Mengganti / Mereset Logo Toko | Tidak | Ya |
| Mengubah Alamat, Telepon, Footer, Ukuran Bill, & Auto-Preview | Tidak | Ya |

---

## 4. Kebutuhan Fungsional & Acceptance Criteria

### 4.1 Pengaturan Logo & Template Bill di CMS (`FR-CMS-BILL`)

- **`FR-CMS-BILL-01` — Pengaturan Template Struk & Logo di CMS**
  - Admin membuka `CMS -> Pengaturan`, lalu mengetuk kartu **`Template Struk & Logo Bill`** (atau dari dialog Branding yang terhubung ke data `BrandSettings` yang sama).
  - **Acceptance Criteria:**
    - *Given* Admin membuka modal Template Struk & Logo Bill, *when* Admin mengunggah gambar logo valid (PNG/JPG/WebP <= 2 MB), *then* logo tersimpan secara lokal (file lokal di Native, data URI di Web/Chrome) dan langsung muncul di area **Live Preview Bill** tanpa restart aplikasi.
    - *Given* Admin mengunggah file bukan gambar (magic bytes tidak cocok) atau ukuran `> 2 MB`, *then* sistem menolak file dan menampilkan pesan error yang jelas tanpa menimpa logo sebelumnya.
    - *Given* Admin mengubah Alamat, Telepon, Footer, Lebar Struk (`58mm` / `80mm`), atau toggle `Tampilkan Logo`, *then* area **Live Preview Bill** di sisi kanan langsung berubah secara real-time sebelum disimpan.
    - *Given* Admin menekan `Simpan`, *then* semua pengaturan tersimpan atomik di tabel `app_settings` dan langsung berlaku untuk seluruh Preview Bill di POS maupun Riwayat Nota.

- **`FR-CMS-BILL-02` — Reset Logo ke Default**
  - *Given* toko memiliki logo custom, *when* Admin menekan `Reset Logo`, *then* file logo lama (yang berada di dalam direktori dokumen aplikasi) dihapus, `store_logo_path` dikosongkan, dan Preview Bill langsung kembali menampilkan monogram nama toko (atau logo default SakuPOS).

### 4.2 Komponen & Modal Preview Bill (`FR-BILL`)

- **`FR-BILL-01` — Tampilan Struk Offline (`ReceiptBillView`)**
  - *Given* transaksi `completed` dengan item produk dan/atau bundling, *when* Preview Bill dibuka, *then* struk menampilkan logo (sesuai toggle CMS), identitas toko (nama, alamat, telepon jika diisi), nomor nota, waktu, kasir, tipe pesanan, metode bayar, daftar item beserta qty dan subtotal, diskon (jika ada), total bayar, uang diterima & kembalian (jika Cash), serta pesan footer dari CMS.
  - *Given* transaksi berstatus `voided`, *then* Preview Bill tetap bisa dilihat dengan penanda jelas **`VOID (DIBATALKAN)`** serta mencantumkan nama pengotorisasi dan alasan void.
  - *Given* `store_address`, `store_phone`, atau `receipt_footer` kosong, *then* baris kosong tidak dirender (tidak ada ruang kosong berantakan).

- **`FR-BILL-02` — Akses Cepat Setelah Checkout di POS**
  - *Given* pengaturan `bill_auto_preview = false` (default), *when* checkout Cash atau QRIS selesai, *then* Snackbar sukses tampil dengan tombol aksi **`Lihat Bill`**; mengetuknya membuka `BillPreviewModal` untuk transaksi tersebut.
  - *Given* pengaturan `bill_auto_preview = true`, *when* checkout selesai, *then* `BillPreviewModal` langsung terbuka otomatis setelah modal pembayaran tertutup.

- **`FR-BILL-03` — Akses dari Detail Transaksi (Riwayat & Laporan)**
  - *Given* kasir atau Admin membuka `TransactionDetailModal` dari Riwayat Hari Ini atau Laporan Keuangan, *when* mengetuk tombol **`Preview Bill`**, *then* `BillPreviewModal` terbuka menampilkan struk lengkap transaksi tersebut.

- **`FR-BILL-04` — Simpan / Bagikan Struk sebagai PNG Offline**
  - *Given* `BillPreviewModal` sedang terbuka, *when* pengguna menekan **`Simpan / Bagikan PNG`**, *then* widget struk di-capture lewat `RepaintBoundary` (`pixelRatio: 3.0`) menjadi file PNG bernama `bill_<invoiceNo>.png` dan disimpan/dibagikan secara offline (download/share di Chrome Web, Save Dialog di Windows, Share Sheet di Android).
  - *Given* proses capture/simpan sedang berjalan, *then* tombol menampilkan state loading dan mencegah klik ganda; jika gagal, tampil pesan error ramah tanpa menutup modal.

---

## 5. Spesifikasi Data (`app_settings` Keys)

Tidak memerlukan migrasi skema tabel baru (`schemaVersion` tetap `3`). Seluruh pengaturan baru disimpan pada tabel `app_settings` dan dibaca lewat `BrandSettings`:

| Key `app_settings` | Tipe String Tersimpan | Default | Keterangan |
| --- | --- | --- | --- |
| `store_name` | Text (existing) | `SakuPOS` | Nama toko di header app & bill |
| `store_tagline` | Text (existing) | `Mini POS & CMS` | Subjudul opsional |
| `store_logo_path` | Path / Data URI (existing) | `''` | Logo lokal (Native file / Web data URI) |
| `invoice_prefix` | Alfanumerik max 6 (existing) | `INV` | Prefix nomor nota |
| `store_address` | Text max 160 char (**baru**) | `''` | Alamat toko pada header bill |
| `store_phone` | Text max 32 char (**baru**) | `''` | Nomor telepon / WA pada header bill |
| `receipt_footer` | Text max 160 char (**baru**) | `Terima kasih atas kunjungan Anda!` | Pesan penutup di bawah bill |
| `bill_show_logo` | `'true'` / `'false'` (**baru**) | `'true'` | Tampilkan/sembunyikan logo di bill |
| `bill_paper_width` | `'58mm'` / `'80mm'` (**baru**) | `'58mm'` | Lebar tampilan struk |
| `bill_auto_preview` | `'true'` / `'false'` (**baru**) | `'false'` | Otomatis buka bill setelah checkout |

---

## 6. Kebutuhan Non-Fungsional & Keamanan

1. **Zero New Dependencies:** Memanfaatkan `RepaintBoundary` (Flutter SDK), `file_picker`, dan `share_plus` yang sudah ada di `pubspec.yaml`.
2. **Validasi Upload Logo:**
   - Ukuran file maksimal **2 MB** (`2 * 1024 * 1024` bytes).
   - Validasi header magic bytes untuk PNG (`89 50 4E 47`), JPEG (`FF D8 FF`), dan WebP (`52 49 46 46 ... 57 45 42 50`).
   - Saat menghapus logo lama di Native IO (`deleteLocalImage`), pastikan canonical path file berada di dalam direktori dokumen aplikasi (`getApplicationDocumentsDirectory()`).
3. **Kualitas UI (Anti-Slop & Aksesibilitas):**
   - Mengikuti token `AppColors` & `AppTextStyles` (latar struk `#FFFFFF`, border hairline `#E5E2DC`, angka memakai `tabularFigures`, kontras teks utama >= 4.5:1).
   - Semua tombol memiliki tinggi minimal `44px`, label aksesibel, dan modal dapat ditutup dengan `Escape`.
   - Tidak ada teks marketing atau dekorasi berlebihan pada kertas struk.
4. **Kompatibilitas Chrome Web Testing:**
   - Semua fitur (upload logo data-URI, live preview bill, checkout -> preview bill, export PNG) wajib berjalan mulus di Chrome (`flutter run -d chrome`) dan terverifikasi lewat unit & widget test.
