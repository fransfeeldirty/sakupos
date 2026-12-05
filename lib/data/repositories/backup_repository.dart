import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/date_formatter.dart';
import '../../core/utils/platform_file.dart';
import '../db/app_database.dart';
import 'finance_repository.dart';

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
    final now = DateTime.now();
    final stamp =
        '${toCompactDate(now)}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}${now.second.toString().padLeft(2, '0')}';
    final backupPath =
        await prepareBackupFilePath('seporsi_backup_$stamp.sqlite');

    final escaped = backupPath.replaceAll("'", "''");
    await _db.customStatement("VACUUM INTO '$escaped';");

    if (!await fileExistsAtPath(backupPath)) {
      throw BackupException('Gagal membuat file backup database.');
    }

    await shareBackupFile(backupPath, 'Backup Database Kafe Seporsi POS');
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
    final startIso = toIsoDate(startDate);
    final endIso = toIsoDate(endDate);
    final fileName = 'laporan_seporsi_${startIso}_sd_$endIso.csv';

    String esc(Object? v) {
      final s = (v ?? '').toString();
      if (s.contains(',') || s.contains('"') || s.contains('\n')) {
        return '"${s.replaceAll('"', '""')}"';
      }
      return s;
    }

    final buf = StringBuffer();
    buf.write('\uFEFF');
    buf.writeln('LAPORAN KEUANGAN KAFE SEPORSI');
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
      subject: 'Laporan Keuangan Seporsi ($startIso - $endIso)',
    );
  }
}

final backupRepositoryProvider = Provider<BackupRepository>((ref) {
  ref.watch(appDatabaseProvider);
  return BackupRepository(ref);
});
