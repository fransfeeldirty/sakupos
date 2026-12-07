# SakuPOS - Mini POS & CMS Offline untuk UMKM

Aplikasi kasir (**Point of Sale**) & manajemen toko (**CMS**) yang dirancang **100% offline-first** menggunakan Flutter & SQLite lokal (Drift). Cocok untuk kedai kopi, warung makan, bakery, maupun toko UMKM yang membutuhkan kasir cepat tanpa ketergantungan internet atau biaya langganan bulanan.

## Preview Aplikasi

| Layar Kunci PIN (Kasir & Admin) | Kasir Split-View (Dual Pricing & Bundling) |
| :---: | :---: |
| ![Layar PIN Lock SakuPOS](docs/screenshots/01_pin_lock.png) | ![Kasir POS SakuPOS](docs/screenshots/02_pos_kasir.png) |

| CMS - Laporan Keuangan & Riwayat Nota | CMS - Custom Branding, QRIS & Backup SQLite |
| :---: | :---: |
| ![Laporan Keuangan SakuPOS](docs/screenshots/03_cms_reports.png) | ![Pengaturan Branding SakuPOS](docs/screenshots/04_cms_branding.png) |

## Fitur Utama

- **100% Offline-First (SQLite Lokal):** Semua data menu, stok, transaksi, pengeluaran, dan laporan tersimpan aman di perangkat (Android Tablet, Windows Desktop, & Web).
- **Kasir Split-View Landscape:** Katalog menu dengan pencarian, filter kategori, paginasi cepat, keranjang real-time, dan tombol **Dine In / Online** (*Dual Pricing*).
- **Pembayaran Cash & QRIS Offline:** Numpad layar sentuh + dukungan keyboard fisik desktop, pecahan cepat (`Uang Pas`, `Rp 10.000`, `Rp 20.000`, `Rp 50.000`, `Rp 100.000`), hitung kembalian otomatis, dan tampilan gambar QRIS merchant offline.
- **Manajemen Stok Atomik & Bundling:** Pemotongan stok produk satuan maupun komponen paket bundling secara atomik (*ACID transaction*) serta dukungan **Void Bill** (otorisasi PIN Admin + opsi kembalikan stok otomatis).
- **Multi-Brand / White-Label:** Ubah logo, nama toko/aplikasi, tagline, prefix nomor nota, hingga pembuatan **Shortcut Beranda Android** memakai logo & nama usaha sendiri langsung dari menu Pengaturan.
- **CMS Lengkap (Khusus Admin):**
  - Kategori & Menu (harga Dine In & Online, stok)
  - Paket Bundling
  - Diskon (persen / nominal + izin akses Staff)
  - Catatan Pengeluaran Harian
  - Laporan Keuangan (omzet, pengeluaran, laba bersih, breakdown Cash/QRIS & Dine In/Online, export CSV)
  - Manajemen User & PIN 6 digit (Admin & Staff) + Backup/Restore database `.sqlite`

## Akses Awal (Install Baru)

- **Role:** System Admin (`Admin`)
- **PIN Default:** `123456` *(segera ubah PIN melalui menu `CMS Admin → User & Pengaturan`)*

## Unduh Rilis Siap Pakai

Rilis resmi **Android APK** & **Windows Desktop (.zip)** tersedia di:
👉 https://github.com/harismuda/sakupos/releases/latest

## Menjalankan Secara Lokal

Prasyarat: **Flutter 3.47.1** (Dart 3.13.1).

```bash
# 1. Install dependencies
flutter pub get

# 2. Jalankan di Chrome (Web)
flutter run -d chrome

# 3. Jalankan di Windows Desktop (membutuhkan Visual Studio C++ Desktop workload)
flutter run -d windows

# 4. Jalankan static analysis & seluruh unit/widget test
flutter analyze
flutter test
```

## Tech Stack

- **Framework:** Flutter (`3.47.1`) & Dart (`3.13.1`)
- **Database Lokal:** Drift (`drift` + `drift_flutter`) SQLite
- **State Management:** Riverpod (`flutter_riverpod`)
- **Routing:** GoRouter (`go_router`)
- **UI & Ikon:** Bundled Poppins Fonts + Font Awesome (`font_awesome_flutter`)

## Kontribusi

Kontribusi dari komunitas sangat terbuka! Sebelum melaporkan bug atau mengirim Pull Request, silakan baca [CONTRIBUTING.md](CONTRIBUTING.md) dan [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md).

## Dukung Pengembangan SakuPOS

SakuPOS dapat digunakan **100% gratis** untuk operasional UMKM Anda. Jika aplikasi ini bermanfaat untuk usaha Anda, Anda bisa mendukung pengembangannya secara sukarela melalui:

- **Saweria (QRIS / GoPay / OVO / DANA / ShopeePay):** https://saweria.co/harisiskandarmuda20
- **SociaBuzz Tribe:** https://sociabuzz.com/harismuda/tribe

## License

SakuPOS adalah aplikasi POS UMKM yang berjalan **100% offline** dan dirilis di bawah **SakuPOS Source-Available License v1.0** - lihat file [LICENSE](LICENSE) untuk ketentuan lengkapnya.

- **Gratis 100%:** Diizinkan untuk diunduh, dipasang, dan dipakai secara gratis untuk operasional toko/UMKM milik sendiri (termasuk menyesuaikan nama & logo toko lewat menu Pengaturan bawaan, dengan tetap mempertahankan nama aplikasi dan ikon utama SakuPOS di launcher). Dukungan sukarela (donasi/tip seperti Saweria atau SociaBuzz) diperbolehkan selama aplikasi tetap gratis untuk penggunaan UMKM sendiri.
- **Perlu Lisensi Komersial:** Memodifikasi build untuk mengganti nama/ikon launcher, distribusi ulang komersial, penjualan/penyewaan ulang, *white-label*, layanan SaaS berbayar, atau penyerahan proyek klien berbayar dari kode/aplikasi ini memerlukan izin tertulis dan **Lisensi Komersial** dari Pemilik Hak Cipta.
