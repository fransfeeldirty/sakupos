import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/date_formatter.dart';
import '../../core/utils/platform_file.dart';
import '../db/app_database.dart';
import 'finance_repository.dart';

const String kDefaultStoreName = 'Kafe Seporsi';
const String kDefaultStoreTagline = 'Mini POS & CMS';
const String kDefaultInvoicePrefix = 'INV';

class BrandSettings {
  const BrandSettings({
    this.storeName = kDefaultStoreName,
    this.storeTagline = kDefaultStoreTagline,
    this.logoPath = '',
    this.invoicePrefix = kDefaultInvoicePrefix,
    this.qrisNmid = '',
    this.qrisImagePath = '',
  });

  final String storeName;
  final String storeTagline;
  final String logoPath;
  final String invoicePrefix;
  final String qrisNmid;
  final String qrisImagePath;

  bool get hasCustomLogo => hasValidLocalImage(logoPath);

  /// True when still using the built-in default Kafe Seporsi branding without custom logo.
  bool get usesDefaultSeporsiLogo =>
      !hasCustomLogo &&
      storeName.trim().toLowerCase() == kDefaultStoreName.toLowerCase();

  /// Generates a crisp 1–2 letter monogram from [storeName] when custom brand has no uploaded logo yet.
  String get monogram {
    final words = storeName
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return 'P';
    if (words.length == 1) {
      final w = words.first;
      return w.substring(0, w.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${words[0][0]}${words[1][0]}'.toUpperCase();
  }

  /// Safe filename slug derived from [storeName] for CSV & backup exports.
  String get fileSlug {
    final slug = storeName
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return slug.isEmpty ? 'pos' : slug;
  }

  factory BrandSettings.fromMap(Map<String, String> map) {
    final rawName = (map['store_name'] ?? '').trim();
    final rawTagline = (map['store_tagline'] ?? '').trim();
    final rawPrefix = (map['invoice_prefix'] ?? '').trim();
    return BrandSettings(
      storeName: rawName.isEmpty ? kDefaultStoreName : rawName,
      storeTagline: rawTagline.isEmpty ? kDefaultStoreTagline : rawTagline,
      logoPath: map['store_logo_path'] ?? '',
      invoicePrefix: rawPrefix.isEmpty ? kDefaultInvoicePrefix : rawPrefix,
      qrisNmid: map['qris_nmid'] ?? '',
      qrisImagePath: map['qris_image_path'] ?? '',
    );
  }
}

class BackupException implements Exception {
  BackupException(this.message);
  final String message;

  @override
  String toString() => message;
}

class BackupRepository {
  BackupRepository(this._ref);

  final Ref _ref;

  AppDatabase get _db => _ref.read(appDatabaseProvider);

  bool get supportsSqliteFileBackup => kSupportsNativeSqliteBackup;

  Stream<Map<String, String>> watchSettings() {
    return _db.select(_db.appSettings).watch().map((rows) {
      return {for (final r in rows) r.key: r.value};
    });
  }

  Stream<BrandSettings> watchBrandSettings() {
    return watchSettings().map(BrandSettings.fromMap);
  }

  Future<BrandSettings> getBrandSettings() async {
    final rows = await _db.select(_db.appSettings).get();
    return BrandSettings.fromMap({for (final r in rows) r.key: r.value});
  }

  Future<String> getSetting(String key, {String fallback = ''}) async {
    final row = await (_db.select(_db.appSettings)
          ..where((s) => s.key.equals(key)))
        .getSingleOrNull();
    return row?.value ?? fallback;
  }

  Future<void> setSetting(String key, String value) async {
    await _db.into(_db.appSettings).insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: key, value: value),
        );
  }

  /// Updates white-label brand identity settings atomically.
  Future<void> saveBrandIdentity({
    required String storeName,
    required String storeTagline,
    required String invoicePrefix,
  }) async {
    final cleanName = storeName.trim();
    if (cleanName.isEmpty) {
      throw BackupException('Nama aplikasi / toko wajib diisi.');
    }
    final cleanTagline = storeTagline.trim().isEmpty
        ? kDefaultStoreTagline
        : storeTagline.trim();
    final cleanPrefix = invoicePrefix
        .trim()
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9]'), '');
    final finalPrefix = cleanPrefix.isEmpty
        ? kDefaultInvoicePrefix
        : (cleanPrefix.length > 6 ? cleanPrefix.substring(0, 6) : cleanPrefix);

    await _db.transaction(() async {
      await setSetting('store_name', cleanName);
      await setSetting('store_tagline', cleanTagline);
      await setSetting('invoice_prefix', finalPrefix);
    });
  }

  /// Stores a custom brand logo locally (file copy on Native, data URI on Web).
  Future<String> saveBrandLogoBytes({
    required Uint8List bytes,
    required String fileName,
  }) async {
    if (bytes.isEmpty) {
      throw BackupException('File gambar logo kosong.');
    }
    final prevValue = await getSetting('store_logo_path');
    final savedValue = await saveLocalImageBytes(
      bytes: bytes,
      fileName: fileName,
      folderName: 'brand',
      filePrefix: 'brand_logo',
      previousValue: prevValue,
    );
    await setSetting('store_logo_path', savedValue);
    return savedValue;
  }

  Future<void> clearBrandLogo() async {
    final prevValue = await getSetting('store_logo_path');
    if (prevValue.isNotEmpty) {
      await deleteLocalImage(prevValue);
    }
    await setSetting('store_logo_path', '');
  }

  /// Stores merchant QRIS image locally (on-device file on Native, data URI in SQLite on Web).
  Future<String> saveQrisImageBytes({
    required Uint8List bytes,
    required String fileName,
  }) async {
    if (bytes.isEmpty) {
      throw BackupException('File gambar QRIS kosong.');
    }
    final prevValue = await getSetting('qris_image_path');
    final savedValue = await saveQrisBytesLocally(
      bytes: bytes,
      fileName: fileName,
      previousValue: prevValue,
    );
    await setSetting('qris_image_path', savedValue);
    return savedValue;
  }

  Future<void> clearQrisImage() async {
    final prevValue = await getSetting('qris_image_path');
    if (prevValue.isNotEmpty) {
      await deleteSavedQrisLocally(prevValue);
    }
    await setSetting('qris_image_path', '');
  }

  /// Creates a self-contained `.sqlite` snapshot using SQLite `VACUUM INTO` (Native).
  Future<String> createDatabaseBackup() async {
    if (!kSupportsNativeSqliteBackup) {
      throw BackupException(
        'Backup file .sqlite tersedia saat dijalankan di tablet/desktop (Android & Windows).',
      );
    }
    final brand = await getBrandSettings();
    final now = DateTime.now();
    final stamp =
        '${toCompactDate(now)}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}${now.second.toString().padLeft(2, '0')}';
    final backupPath =
        await prepareBackupFilePath('${brand.fileSlug}_backup_$stamp.sqlite');

    final escaped = backupPath.replaceAll("'", "''");
    await _db.customStatement("VACUUM INTO '$escaped';");

    if (!await fileExistsAtPath(backupPath)) {
      throw BackupException('Gagal membuat file backup database.');
    }

    await shareBackupFile(backupPath, 'Backup Database ${brand.storeName}');
    return backupPath;
  }

  /// Validates and restores a local `.sqlite` backup file, then reopens [AppDatabase].
  Future<void> restoreDatabaseFromBytes(Uint8List bytes) async {
    if (!kSupportsNativeSqliteBackup) {
      throw BackupException(
        'Restore file .sqlite tersedia saat dijalankan di tablet/desktop (Android & Windows).',
      );
    }
    if (bytes.length < 100) {
      throw BackupException('File backup rusak atau terlalu kecil.');
    }

    const expectedHeader = 'SQLite format 3\x00';
    final header = utf8.decode(bytes.sublist(0, 16), allowMalformed: true);
    if (header != expectedHeader) {
      throw BackupException(
        'File yang dipilih bukan file database SQLite (.sqlite) yang valid.',
      );
    }

    final targetPath = await resolveDatabaseFilePath();
    final dbController = _ref.read(appDatabaseProvider.notifier);
    await dbController.replaceAndReopen(() async {
      await replaceNativeSqliteFile(
        targetPath: targetPath,
        restoredBytes: bytes,
      );
    });
  }

  /// Exports the active financial report period to a local UTF-8 `.csv` file (Native & Web).
  Future<String> exportReportCsv({
    required FinancialReportData report,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final brand = await getBrandSettings();
    final startIso = toIsoDate(startDate);
    final endIso = toIsoDate(endDate);
    final fileName = 'laporan_${brand.fileSlug}_${startIso}_sd_$endIso.csv';

    String esc(Object? v) {
      final s = (v ?? '').toString();
      if (s.contains(',') || s.contains('"') || s.contains('\n')) {
        return '"${s.replaceAll('"', '""')}"';
      }
      return s;
    }

    final buf = StringBuffer();
    buf.write('\uFEFF');
    buf.writeln('LAPORAN KEUANGAN ${brand.storeName.toUpperCase()}');
    buf.writeln('Periode,$startIso s/d $endIso');
    buf.writeln('Total Pemasukan (Rp),${report.totalIncome}');
    buf.writeln('Total Pengeluaran (Rp),${report.totalExpenses}');
    buf.writeln('Selisih Bersih (Rp),${report.netProfit}');
    buf.writeln('Jumlah Transaksi Lunas,${report.transactionCount}');
    buf.writeln('Jumlah Nota Void,${report.voidedCount}');
    buf.writeln('Total Nilai Void (Rp),${report.voidedAmount}');
    buf.writeln('Pembayaran Cash (Rp),${report.cashAmount}');
    buf.writeln('Pembayaran QRIS (Rp),${report.qrisAmount}');
    buf.writeln('Pesanan Dine In (Rp),${report.dineInAmount}');
    buf.writeln('Pesanan Online (Rp),${report.onlineAmount}');
    buf.writeln();

    buf.writeln('RIWAYAT TRANSAKSI');
    buf.writeln(
      'Waktu,No Nota,Status,Kasir,Tipe Pesanan,Metode Pembayaran,Subtotal,Diskon,Total Bayar,Uang Diterima,Kembalian,Void Oleh,Alasan Void',
    );
    for (final tx in report.transactions) {
      buf.writeln([
        esc(tx.createdAt.toIso8601String()),
        esc(tx.invoiceNo),
        esc(tx.status == 'voided' ? 'VOID' : 'Lunas'),
        esc(tx.cashierName),
        esc(tx.orderType == 'online' ? 'Online' : 'Dine In'),
        esc(tx.paymentMethod.toUpperCase()),
        tx.subtotal,
        tx.discountAmount,
        tx.totalAmount,
        tx.cashReceived,
        tx.changeAmount,
        esc(tx.voidedByName ?? ''),
        esc(tx.voidReason),
      ].join(','));
    }

    buf.writeln();
    buf.writeln('RIWAYAT PENGELUARAN');
    buf.writeln('Tanggal,Kategori,Nominal,Catatan');
    for (final exp in report.expenses) {
      buf.writeln([
        esc(exp.expenseDate),
        esc(exp.category),
        exp.amount,
        esc(exp.note),
      ].join(','));
    }

    return saveAndShareCsv(
      fileName: fileName,
      csvContent: buf.toString(),
      subject: 'Laporan Keuangan ${brand.storeName} ($startIso - $endIso)',
    );
  }
}

final backupRepositoryProvider = Provider<BackupRepository>((ref) {
  ref.watch(appDatabaseProvider);
  return BackupRepository(ref);
});

final brandSettingsProvider = StreamProvider<BrandSettings>((ref) {
  return ref.watch(backupRepositoryProvider).watchBrandSettings();
});
