import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/app_database.dart';

class ShiftException implements Exception {
  const ShiftException(this.message);
  final String message;

  @override
  String toString() => message;
}

class ShiftRepository {
  ShiftRepository(this._db);

  final AppDatabase _db;

  /// Watches the currently open cashier shift, if any.
  Stream<CashierShift?> watchActiveShift() {
    return (_db.select(_db.cashierShifts)
          ..where((s) => s.status.equals('open'))
          ..orderBy([(s) => OrderingTerm.desc(s.openedAt)])
          ..limit(1))
        .watchSingleOrNull();
  }

  /// Returns the currently open cashier shift, if any.
  Future<CashierShift?> getActiveShift() {
    return (_db.select(_db.cashierShifts)
          ..where((s) => s.status.equals('open'))
          ..orderBy([(s) => OrderingTerm.desc(s.openedAt)])
          ..limit(1))
        .getSingleOrNull();
  }

  /// Watches shift history (newest first) for CMS Laporan Keuangan.
  Stream<List<CashierShift>> watchShiftHistory({int limit = 100}) {
    return (_db.select(_db.cashierShifts)
          ..orderBy([(s) => OrderingTerm.desc(s.openedAt)])
          ..limit(limit))
        .watch();
  }

  /// Opens a new cashier shift with initial cash drawer modal (`openingCash`).
  Future<CashierShift> openShift({
    required int userId,
    required String userName,
    required int openingCash,
    String note = '',
  }) async {
    if (openingCash < 0) {
      throw const ShiftException('Modal awal tidak boleh negatif.');
    }

    return _db.transaction(() async {
      final existing = await getActiveShift();
      if (existing != null) {
        throw ShiftException(
          'Shift aktif oleh ${existing.openedByName} masih terbuka. Tutup shift terlebih dahulu.',
        );
      }

      final now = DateTime.now();
      final id = await _db.into(_db.cashierShifts).insert(
            CashierShiftsCompanion.insert(
              openedByUserId: userId,
              openedByName: userName,
              openedAt: Value(now),
              openingCash: openingCash,
              openingNote: Value(note.trim()),
              status: const Value('open'),
            ),
          );

      return (_db.select(_db.cashierShifts)..where((s) => s.id.equals(id)))
          .getSingle();
    });
  }

  /// Atomically closes an open shift (Blind Closing): aggregates all completed
  /// Cash/QRIS sales and voided bills since `shift.openedAt`, computes
  /// `expectedCash = openingCash + cashSales` and `cashDifference = actualCash - expectedCash`.
  Future<CashierShift> closeShift({
    required int shiftId,
    required int closedByUserId,
    required String closedByName,
    required int actualCash,
    String note = '',
  }) async {
    if (actualCash < 0) {
      throw const ShiftException('Kas fisik aktual tidak boleh negatif.');
    }

    return _db.transaction(() async {
      final shift = await (_db.select(_db.cashierShifts)
            ..where((s) => s.id.equals(shiftId)))
          .getSingleOrNull();
      if (shift == null) {
        throw const ShiftException('Data shift tidak ditemukan.');
      }
      if (shift.status != 'open') {
        throw const ShiftException('Shift ini sudah ditutup sebelumnya.');
      }

      final closedAt = DateTime.now();
      final txs = await (_db.select(_db.transactions)
            ..where(
              (t) =>
                  t.createdAt.isBiggerOrEqualValue(shift.openedAt) &
                  t.createdAt.isSmallerOrEqualValue(closedAt),
            ))
          .get();

      var cashSales = 0;
      var qrisSales = 0;
      var transactionCount = 0;
      var voidCount = 0;
      var voidAmount = 0;

      for (final tx in txs) {
        if (tx.status == 'voided') {
          voidCount += 1;
          voidAmount += tx.totalAmount;
        } else {
          transactionCount += 1;
          if (tx.paymentMethod == 'cash') {
            cashSales += tx.totalAmount;
          } else {
            qrisSales += tx.totalAmount;
          }
        }
      }

      final expectedCash = shift.openingCash + cashSales;
      final cashDifference = actualCash - expectedCash;

      await (_db.update(_db.cashierShifts)..where((s) => s.id.equals(shiftId)))
          .write(
        CashierShiftsCompanion(
          status: const Value('closed'),
          closedByUserId: Value(closedByUserId),
          closedByName: Value(closedByName),
          closedAt: Value(closedAt),
          cashSales: Value(cashSales),
          qrisSales: Value(qrisSales),
          transactionCount: Value(transactionCount),
          voidCount: Value(voidCount),
          voidAmount: Value(voidAmount),
          expectedCash: Value(expectedCash),
          actualCash: Value(actualCash),
          cashDifference: Value(cashDifference),
          closingNote: Value(note.trim()),
        ),
      );

      return (_db.select(_db.cashierShifts)..where((s) => s.id.equals(shiftId)))
          .getSingle();
    });
  }
}

final shiftRepositoryProvider = Provider<ShiftRepository>((ref) {
  return ShiftRepository(ref.watch(appDatabaseProvider));
});

final activeShiftProvider = StreamProvider<CashierShift?>((ref) {
  return ref.watch(shiftRepositoryProvider).watchActiveShift();
});

final shiftHistoryProvider = StreamProvider<List<CashierShift>>((ref) {
  return ref.watch(shiftRepositoryProvider).watchShiftHistory();
});
