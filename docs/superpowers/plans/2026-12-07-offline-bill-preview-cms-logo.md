# Offline Preview Bill & Custom Logo via CMS Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Menambahkan fitur Preview Bill (struk digital 100% offline dengan ekspor PNG) serta pengaturan Logo & Template Bill dengan Live Preview di CMS SakuPOS, siap dijalankan dan diuji di Chrome, Android, dan Windows.

**Architecture:** Memperluas `BrandSettings` dan `BackupRepository` menggunakan tabel `app_settings` yang sudah ada (tanpa migrasi skema DB baru). Widget murni `ReceiptBillView` dipakai ulang di dua tempat: modal `BillPreviewModal` (POS & Riwayat Nota) dan Live Preview di `CMS -> Pengaturan`. Ekspor PNG memakai `RepaintBoundary.toImage` bawaan Flutter + helper platform `saveAndSharePng` (IO & Web) tanpa menambah dependency eksternal.

**Tech Stack:** Flutter `3.47.1` / Dart `3.13.1`, Drift SQLite, Riverpod, `file_picker`, `share_plus`, `flutter_test` (VM & Chrome).

**Spec:** [docs/PRD_bill_preview_cms_logo.md](../../PRD_bill_preview_cms_logo.md)

## Global Constraints

- 100% offline: dilarang memanggil API eksternal atau menambah dependency baru di `pubspec.yaml`.
- Semua nominal uang wajib `int` (Rupiah penuh, tanpa `double`) dan diformat dengan `formatRupiah()`.
- Tidak ada migrasi `schemaVersion` DB; seluruh konfigurasi bill disimpan di tabel `app_settings`.
- Validasi gambar logo wajib menolak file > 2 MB (`2 * 1024 * 1024` bytes) dan magic bytes selain PNG/JPEG/WebP.
- UI mengikuti `AppColors`, `AppTextStyles`, `tabularFigures`, tap target minimal `44px`, dan dapat ditutup dengan `Escape`.
- Semua perubahan wajib lulus `flutter analyze`, `flutter test`, dan verifikasi visual di Chrome (`flutter run -d chrome`).

## Review Focus

- **Logo file korup atau bukan gambar (mis. `.txt` di-rename jadi `.png`) atau ukuran > 2 MB:** `validateImageBytes()` harus menolak file dengan `BackupException` sebelum menulis ke disk/SQLite, sehingga logo lama tetap aman.
- **Logo path di `app_settings` menunjuk file di luar app directory atau sudah terhapus:** `deleteLocalImage()` hanya boleh menghapus file di dalam `getApplicationDocumentsDirectory()`; `ReceiptBillView` harus fallback rapi ke monogram/logo default tanpa crash.
- **Field alamat, telepon, atau footer kosong / sangat panjang (160+ karakter):** Baris kosong tidak boleh dirender; teks panjang harus wrap rapi di lebar `58mm` (`300px`) maupun `80mm` (`360px`) tanpa overflow horizontal.
- **Transaksi berstatus `voided` atau memiliki diskon Rp 0 vs > 0:** Baris diskon hanya tampil saat `discountAmount > 0`; transaksi `voided` wajib menampilkan banner `VOID (DIBATALKAN)`, pengotorisasi, dan alasan void.
- **Export PNG di Web (Chrome) vs Native (Windows/Android):** `saveAndSharePng` di Web harus memicu unduhan/share browser dari `Uint8List` tanpa memanggil `dart:io`, sedangkan di Windows membuka Save Dialog dengan fallback ke `Documents/exports`.

---

## File Structure

- Modify: `lib/core/utils/platform_file.dart` (export `saveAndSharePng` & `validateImageBytes`)
- Modify: `lib/core/utils/platform_file_io.dart` (implementasi `saveAndSharePng` + path containment check di `deleteLocalImage`)
- Modify: `lib/core/utils/platform_file_web.dart` (implementasi `saveAndSharePng` untuk Chrome/Web)
- Create: `lib/core/utils/image_validator.dart` (pure Dart magic-bytes & max-size 2 MB validator, mudah di-unit-test)
- Modify: `lib/data/repositories/backup_repository.dart` (perluas `BrandSettings` dengan field bill + method `saveBillTemplateSettings` + panggil `validateImageBytes` di `saveBrandLogoBytes`)
- Create: `lib/core/widgets/receipt_bill_view.dart` (pure reusable widget struk `58mm`/`80mm` dengan logo dari `BrandSettings`)
- Create: `lib/features/pos/widgets/bill_preview_modal.dart` (modal `showBillPreviewModal` + `RepaintBoundary` export PNG)
- Modify: `lib/features/cms/settings_page.dart` (tambah tile `Template Struk & Logo Bill` + dialog split-view dengan Live Preview `ReceiptBillView`)
- Modify: `lib/features/pos/pos_screen.dart` (tombol `Lihat Bill` pada snackbar sukses + auto-open jika `brand.billAutoPreview`)
- Modify: `lib/features/pos/widgets/transaction_detail_modal.dart` (tambah tombol `Preview Bill`)
- Create: `test/core/image_validator_test.dart`
- Create: `test/data/brand_bill_settings_test.dart`
- Create: `test/features/receipt_bill_widget_test.dart`

---

### Task 1: Pure Image Validator (Magic Bytes & Max 2 MB) + Path Containment

**Files:**
- Create: `lib/core/utils/image_validator.dart`
- Modify: `lib/core/utils/platform_file_io.dart:61-69`
- Test: `test/core/image_validator_test.dart`

**Interfaces:**
- Consumes: none
- Produces:
  - `const int kMaxUploadedImageBytes = 2 * 1024 * 1024;`
  - `String? validateUploadedImageBytes(Uint8List bytes)` (returns `null` if valid PNG/JPEG/WebP <= 2 MB, else Indonesian error message)

- [ ] **Step 1: Write the failing test**

Create `test/core/image_validator_test.dart`:
```dart
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:seporsi_mini_pos/core/utils/image_validator.dart';

void main() {
  test('accepts valid PNG, JPEG, and WebP magic bytes under 2 MB', () {
    final png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0]);
    final jpg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0, 0, 0, 0, 0, 0, 0, 0]);
    final webp = Uint8List.fromList([0x52, 0x49, 0x46, 0x46, 0, 0, 0, 0, 0x57, 0x45, 0x42, 0x50]);

    expect(validateUploadedImageBytes(png), isNull);
    expect(validateUploadedImageBytes(jpg), isNull);
    expect(validateUploadedImageBytes(webp), isNull);
  });

  test('rejects empty bytes, non-image bytes, and files over 2 MB', () {
    expect(validateUploadedImageBytes(Uint8List(0)), isNotNull);
    expect(
      validateUploadedImageBytes(Uint8List.fromList('not an image file'.codeUnits)),
      isNotNull,
    );
    final oversized = Uint8List(kMaxUploadedImageBytes + 1);
    oversized.setRange(0, 4, [0x89, 0x50, 0x4E, 0x47]);
    expect(validateUploadedImageBytes(oversized), contains('2 MB'));
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/core/image_validator_test.dart`
Expected: FAIL (file `image_validator.dart` not found)

- [ ] **Step 3: Implement `image_validator.dart` and path containment in `platform_file_io.dart`**

In `lib/core/utils/image_validator.dart`, implement `kMaxUploadedImageBytes` and `validateUploadedImageBytes(Uint8List bytes)` checking empty, size > 2 MB, and PNG/JPEG/WebP headers.
In `lib/core/utils/platform_file_io.dart`, update `deleteLocalImage(String savedValue)` so it resolves `p.canonicalize(savedValue)` and returns immediately without deleting if it is not inside `p.canonicalize(appDir.path)`.

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/core/image_validator_test.dart`
Expected: PASS (2/2 tests passed)

- [ ] **Step 5: Commit**

```bash
git add lib/core/utils/image_validator.dart lib/core/utils/platform_file_io.dart test/core/image_validator_test.dart
git commit -m "feat(security): add image magic-byte & size validation and path-safe delete"
```

---

### Task 2: Extend `BrandSettings` & `BackupRepository` for Bill Template Settings

**Files:**
- Modify: `lib/data/repositories/backup_repository.dart:11-177`
- Test: `test/data/brand_bill_settings_test.dart`

**Interfaces:**
- Consumes: `validateUploadedImageBytes(Uint8List bytes)` from Task 1
- Produces:
  - `BrandSettings` fields: `storeAddress` (`String`), `storePhone` (`String`), `receiptFooter` (`String`, default `'Terima kasih atas kunjungan Anda!'`), `billShowLogo` (`bool`, default `true`), `billPaperWidth` (`String`, `'58mm'` | `'80mm'`, default `'58mm'`), `billAutoPreview` (`bool`, default `false`)
  - `BackupRepository.saveBillTemplateSettings({required String storeAddress, required String storePhone, required String receiptFooter, required bool billShowLogo, required String billPaperWidth, required bool billAutoPreview}) -> Future<void>`

- [ ] **Step 1: Write the failing test**

Create `test/data/brand_bill_settings_test.dart` using `createTestDatabase()` from `test/test_helpers.dart` (testing `BrandSettings.fromMap` defaults, clamping/trimming of `storeAddress`/`storePhone`/`receiptFooter`, `billPaperWidth` fallback to `'58mm'` for invalid values, persistence via `saveBillTemplateSettings`, and rejection of invalid logo bytes in `saveBrandLogoBytes`).

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/data/brand_bill_settings_test.dart`
Expected: FAIL (missing getters/method on `BrandSettings` / `BackupRepository`)

- [ ] **Step 3: Implement `BrandSettings` extensions and `saveBillTemplateSettings`**

In `lib/data/repositories/backup_repository.dart`:
- Add `kDefaultReceiptFooter = 'Terima kasih atas kunjungan Anda!'`, `kDefaultBillPaperWidth = '58mm'`.
- Add the 6 fields to `BrandSettings` and parse them in `BrandSettings.fromMap(Map<String, String> map)`.
- Add `saveBillTemplateSettings(...)` writing all 6 keys atomically inside `_db.transaction(...)`, trimming strings and capping `storeAddress` (160), `storePhone` (32), `receiptFooter` (160), and validating `billPaperWidth` in `{'58mm', '80mm'}`.
- Call `validateUploadedImageBytes(bytes)` inside `saveBrandLogoBytes(...)` and throw `BackupException(err)` if non-null.

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/data/brand_bill_settings_test.dart`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add lib/data/repositories/backup_repository.dart test/data/brand_bill_settings_test.dart
git commit -m "feat(data): extend BrandSettings and BackupRepository for bill template config"
```

---

### Task 3: Offline PNG Export Helper (`saveAndSharePng`) for IO & Web (Chrome)

**Files:**
- Modify: `lib/core/utils/platform_file.dart`
- Modify: `lib/core/utils/platform_file_io.dart`
- Modify: `lib/core/utils/platform_file_web.dart`

**Interfaces:**
- Consumes: `file_picker`, `share_plus`, `web` (already in `pubspec.yaml`)
- Produces:
  - `Future<String> saveAndSharePng({required String fileName, required Uint8List pngBytes, required String subject})`

- [ ] **Step 1: Add `saveAndSharePng` signature to IO and Web implementations**

- In `lib/core/utils/platform_file_io.dart`: on desktop (`_isDesktop`), call `FilePicker.saveFile(fileName: fileName, bytes: pngBytes, mimeType: 'image/png', dialogTitle: subject)` with fallback to `Documents/exports/<fileName>`; on mobile (Android), write to `Documents/exports/<fileName>` and call `SharePlus.instance.share(...)`.
- In `lib/core/utils/platform_file_web.dart`: create a browser `<a download>` Blob download (via `package:web/web.dart` `URL.createObjectURL` + anchor click) so Chrome immediately downloads `bill_<invoiceNo>.png` 100% offline without needing Web Share API support.

- [ ] **Step 2: Verify compilation and static analysis**

Run: `flutter analyze`
Expected: `No issues found!`

- [ ] **Step 3: Commit**

```bash
git add lib/core/utils/platform_file.dart lib/core/utils/platform_file_io.dart lib/core/utils/platform_file_web.dart
git commit -m "feat(platform): add offline saveAndSharePng helper for IO and Chrome Web"
```

---

### Task 4: Reusable `ReceiptBillView` Widget & `BillPreviewModal`

**Files:**
- Create: `lib/core/widgets/receipt_bill_view.dart`
- Create: `lib/features/pos/widgets/bill_preview_modal.dart`
- Test: `test/features/receipt_bill_widget_test.dart`

**Interfaces:**
- Consumes:
  - `BrandSettings` from Task 2
  - `saveAndSharePng` from Task 3
  - `Transaction`, `TransactionItem` from `app_database.dart`
- Produces:
  - `class ReceiptBillView extends StatelessWidget` accepting `({required BrandSettings brand, required String invoiceNo, required DateTime createdAt, required String cashierName, required String orderType, required String paymentMethod, required List<ReceiptBillLine> items, required int subtotal, required int discountAmount, required int totalAmount, required int cashReceived, required int changeAmount, String status = 'completed', String? voidedByName, DateTime? voidedAt, String voidReason = ''})`
  - `class ReceiptBillLine` (`itemName`, `unitPrice`, `qty`, `lineTotal`, `isBundle`)
  - `Future<void> showBillPreviewModal(BuildContext context, {required Transaction transaction, List<TransactionItem>? items})`

- [ ] **Step 1: Write the failing widget test**

Create `test/features/receipt_bill_widget_test.dart` testing:
1. Renders store name, address, phone, footer, invoiceNo, items, subtotal, discount (when > 0), total, cash received & change for `cash` order, and hides logo when `billShowLogo == false`.
2. Hides discount row when `discountAmount == 0` and omits empty address/phone/footer cleanly.
3. Renders `VOID (DIBATALKAN)` badge, `voidedByName`, and `voidReason` when `status == 'voided'`.
4. Respects `58mm` (`300.0`) vs `80mm` (`360.0`) container width without overflow on long item names (80 chars) and long address (160 chars).

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/features/receipt_bill_widget_test.dart`
Expected: FAIL (`receipt_bill_view.dart` not found)

- [ ] **Step 3: Implement `ReceiptBillView` and `BillPreviewModal`**

- In `lib/core/widgets/receipt_bill_view.dart`: build crisp white receipt card (`#FFFFFF`, hairline border `#E5E2DC`, dashed divider, `AppTextStyles.tabular` for all prices/numbers, logo rendered via `buildLocalImageWidget` when `brand.billShowLogo` is true).
- In `lib/features/pos/widgets/bill_preview_modal.dart`: wrap `ReceiptBillView` in a `RepaintBoundary(key: _boundaryKey)`, load `TransactionItem` via `financeRepositoryProvider.getTransactionItems(transaction.id)` when `items == null`, provide `Simpan / Bagikan PNG` button (captures `toImage(pixelRatio: 3.0)` -> `ByteData(format: ImageByteFormat.png)` -> `saveAndSharePng`) and `Tutup` button (`Escape` supported via `Dialog`).

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/features/receipt_bill_widget_test.dart`
Expected: PASS (all 4 test cases passed)

- [ ] **Step 5: Commit**

```bash
git add lib/core/widgets/receipt_bill_view.dart lib/features/pos/widgets/bill_preview_modal.dart test/features/receipt_bill_widget_test.dart
git commit -m "feat(bill): add ReceiptBillView widget and offline PNG BillPreviewModal"
```

---

### Task 5: CMS Template Struk & Logo Bill Dialog (with Live Preview)

**Files:**
- Modify: `lib/features/cms/settings_page.dart:432-472` (add `_SettingsActionTile` for `Template Struk & Logo Bill`) and append `_BillTemplateSettingsDialog`

**Interfaces:**
- Consumes: `BrandSettings`, `BackupRepository.saveBillTemplateSettings`, `BackupRepository.saveBrandLogoBytes`, `BackupRepository.clearBrandLogo`, `ReceiptBillView`
- Produces: CMS modal allowing Admin to upload/reset logo and edit address/phone/footer/paper width/show-logo/auto-preview with side-by-side Live Preview using sample bill items.

- [ ] **Step 1: Add `Template Struk & Logo Bill` tile and `_BillTemplateSettingsDialog` in `settings_page.dart`**

- Under `Identitas & Tampilan`, add `_SettingsActionTile` titled `'Template Struk & Logo Bill'` showing active paper width pill (`58mm` / `80mm`) and action `'Atur Bill'`.
- Build `_BillTemplateSettingsDialog` (`maxWidth: 880`): left column contains Logo Upload/Reset + Address, Phone, Footer inputs + `58mm`/`80mm` selector + `Tampilkan Logo di Bill` switch + `Buka Bill Otomatis Setelah Checkout` switch; right column renders live `ReceiptBillView` fed by current controller values and live `brand.logoPath`.

- [ ] **Step 2: Run static analysis and tests**

Run: `flutter analyze && flutter test`
Expected: `No issues found!` and all tests PASS

- [ ] **Step 3: Commit**

```bash
git add lib/features/cms/settings_page.dart
git commit -m "feat(cms): add Bill Template & Logo settings modal with live preview"
```

---

### Task 6: Wire Preview Bill into POS Checkout & Transaction Detail + Chrome Verification

**Files:**
- Modify: `lib/features/pos/pos_screen.dart:21-86`
- Modify: `lib/features/pos/widgets/transaction_detail_modal.dart:289-316`

**Interfaces:**
- Consumes: `showBillPreviewModal` (Task 4), `brandSettingsProvider` (Task 2)
- Produces:
  - Post-checkout `Lihat Bill` action on `SnackBar` (plus automatic `showBillPreviewModal` when `brand.billAutoPreview == true`)
  - `Preview Bill` button inside `TransactionDetailModal`

- [ ] **Step 1: Integrate `showBillPreviewModal` into `PosScreen` and `TransactionDetailModal`**

- In `lib/features/pos/pos_screen.dart`: update `_showSuccessSnack(BuildContext context, WidgetRef ref, Transaction tx)` to add `SnackBarAction(label: 'Lihat Bill', onPressed: () => showBillPreviewModal(context, transaction: tx))`, and if `ref.read(brandSettingsProvider).value?.billAutoPreview == true`, call `showBillPreviewModal(context, transaction: tx)` right after checkout.
- In `lib/features/pos/widgets/transaction_detail_modal.dart`: add a `Preview Bill` `TouchButton` (outline variant, `FontAwesomeIcons.receipt`) in the footer action row that invokes `showBillPreviewModal(context, transaction: _tx)`.

- [ ] **Step 2: Run full automated test suite (VM + Chrome)**

Run:
```bash
flutter analyze
flutter test
flutter test --platform chrome test/core/image_validator_test.dart test/features/receipt_bill_widget_test.dart
```
Expected: All static analysis checks and unit/widget tests PASS with 0 errors.

- [ ] **Step 3: Run manual click-through verification in Chrome**

Run: `flutter run -d chrome`
Verify end-to-end in Chrome (landscape viewport):
1. Login Admin (`123456`) -> buka `CMS -> Pengaturan -> Template Struk & Logo Bill`.
2. Upload logo PNG -> verifikasi logo muncul langsung di Live Preview Bill; coba upload file non-gambar -> verifikasi pesan error muncul.
3. Isi alamat, telepon, footer, ubah `58mm` <-> `80mm`, klik `Simpan`.
4. Kembali ke Kasir -> buat produk/transaksi Cash -> klik `Lihat Bill` -> verifikasi logo, alamat, item, kembalian, dan footer tampil sesuai CMS.
5. Klik `Simpan / Bagikan PNG` -> verifikasi file `bill_INV-*.png` terunduh di Chrome.
6. Buka Riwayat Nota / Laporan -> klik `Preview Bill` pada nota lunas dan nota `VOID` -> verifikasi stempel `VOID` tampil.

- [ ] **Step 4: Commit**

```bash
git add lib/features/pos/pos_screen.dart lib/features/pos/widgets/transaction_detail_modal.dart
git commit -m "feat(pos): wire offline Bill Preview after checkout and in transaction detail"
```
