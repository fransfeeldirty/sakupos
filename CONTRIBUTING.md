# Panduan Kontribusi SakuPOS

Terima kasih atas ketertarikan Anda untuk ikut mengembangkan **SakuPOS**! Berikut panduan singkat dan praktis untuk melaporkan masalah, mengusulkan fitur, atau mengirimkan Pull Request (PR).

## 1. Melaporkan Bug & Mengusulkan Fitur

- **Lewat GitHub Issues:** Buka https://github.com/harismuda/sakupos/issues dan pilih template **Laporan Bug** atau **Usulan Fitur**.
- **Langsung dari Aplikasi:** Masuk ke `CMS Admin -> Pengaturan -> Laporkan Bug / Usulkan Fitur`.
- Sertakan informasi sejelas mungkin (versi aplikasi, platform Android/Windows/Web, langkah reproduksi, atau screenshot). **Jangan cantumkan nomor HP, PIN, atau data sensitif toko** karena GitHub Issues bersifat publik.

## 2. Alur Pengiriman Pull Request (PR)

1. **Fork & Clone** repositori `https://github.com/harismuda/sakupos`.
2. **Buat branch baru** dari branch `development` (misal `feat/nama-fitur` atau `fix/nama-bug`).
3. **Jalankan & uji secara lokal/offline:**
   ```bash
   flutter pub get
   flutter analyze
   flutter test
   ```
   Pastikan seluruh perubahan tetap mematuhi arsitektur **100% offline-first**, menjaga integritas stok atomik, dan tidak memicu error/warning pada `flutter analyze` maupun `flutter test`.
4. **Jaga kerapian kode:** Ikuti gaya penulisan Dart/Flutter dan pola arsitektur yang sudah ada di proyek ini.
5. **Kirim Pull Request** ke branch `development` dengan deskripsi singkat yang menjelaskan *apa yang diubah*, *kenapa diubah*, dan *cara mengujinya*.

## 3. Ketentuan Kontribusi Sukarela & Lisensi

- **Bersifat Sukarela:** Seluruh kontribusi (kode, dokumentasi, desain, atau laporan bug) bersifat sukarela tanpa kompensasi, pembagian hasil, royalti, maupun jatah dana dari dukungan/donasi sukarela pengguna (seperti Saweria atau SociaBuzz).
- **Kepatuhan Aturan:** Setiap kontributor wajib mematuhi [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md) dan ketentuan pada [LICENSE](LICENSE) (**SakuPOS Source-Available License v1.0**), termasuk klausul pemberian hak kontribusi PR kepada Pemilik Hak Cipta.
- **Hak Maintainer:** Maintainer berhak penuh untuk meninjau, meminta revisi, menerima, atau menolak setiap Pull Request demi menjaga kualitas, keamanan, dan arah produk SakuPOS.
