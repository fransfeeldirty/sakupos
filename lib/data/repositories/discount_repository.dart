import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/app_database.dart';

class DiscountException implements Exception {
  DiscountException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Pure integer Rupiah discount calculator & validator per FR-POS-06.
abstract final class DiscountCalculator {
  /// Validates discount rules. Returns `null` if valid, or a short error message.
  static String? validate({
    required int subtotal,
    required String type,
    required int value,
  }) {
    if (type == 'none') return null;
    if (value < 0) return 'Nilai diskon tidak boleh negatif';
    if (type == 'percent') {
      if (value > 100) return 'Diskon % maksimal 100%';
      return null;
    }
    if (type == 'fixed') {
      if (subtotal > 0 && value > subtotal) {
        return '> Subtotal';
      }
      if (subtotal == 0 && value > 0) {
        return '> Subtotal';
      }
      return null;
    }
    return 'Tipe diskon tidak valid';
  }

  /// Calculates integer Rupiah discount amount (floor integer division for `%`).
  static int calculateAmount({
    required int subtotal,
    required String type,
    required int value,
  }) {
    if (subtotal <= 0 || value <= 0 || type == 'none') return 0;
    if (type == 'percent') {
      final clamped = value.clamp(0, 100);
      return (subtotal * clamped) ~/ 100;
    }
    if (type == 'fixed') {
      return value;
    }
    return 0;
  }

  /// Calculates final total = subtotal - discountAmount (never negative when valid).
  static int calculateTotal({
    required int subtotal,
    required String type,
    required int value,
  }) {
    final disc = calculateAmount(subtotal: subtotal, type: type, value: value);
    final total = subtotal - disc;
    return total < 0 ? 0 : total;
  }
}

class DiscountRepository {
  DiscountRepository(this._db);

  final AppDatabase _db;

  Stream<List<Discount>> watchAllDiscounts() {
    return (_db.select(_db.discounts)
          ..orderBy([
            (d) => OrderingTerm(expression: d.isActive, mode: OrderingMode.desc),
            (d) => OrderingTerm(expression: d.name),
          ]))
        .watch();
  }

  Stream<List<Discount>> watchActiveDiscountsForRole(String role) {
    final query = _db.select(_db.discounts)
      ..where((d) {
        if (role == 'admin') {
          return d.isActive.equals(true);
        }
        return d.isActive.equals(true) & d.allowStaff.equals(true);
      })
      ..orderBy([(d) => OrderingTerm(expression: d.name)]);
    return query.watch();
  }

  void _validateRule({
    required String name,
    required String type,
    required int value,
  }) {
    if (name.trim().isEmpty) {
      throw DiscountException('Nama aturan diskon wajib diisi.');
    }
    if (type != 'percent' && type != 'fixed') {
      throw DiscountException('Tipe diskon harus persentase atau nominal.');
    }
    if (value <= 0) {
      throw DiscountException('Nilai diskon harus lebih dari 0.');
    }
    if (type == 'percent' && value > 100) {
      throw DiscountException('Nilai diskon persentase maksimal 100%.');
    }
  }

  Future<int> createDiscount({
    required String name,
    required String type,
    required int value,
    required bool allowStaff,
    bool isActive = true,
  }) async {
    _validateRule(name: name, type: type, value: value);
    return _db.into(_db.discounts).insert(
          DiscountsCompanion.insert(
            name: name.trim(),
            type: type,
            value: value,
            allowStaff: Value(allowStaff),
            isActive: Value(isActive),
          ),
        );
  }

  Future<void> updateDiscount({
    required int id,
    required String name,
    required String type,
    required int value,
    required bool allowStaff,
    required bool isActive,
  }) async {
    _validateRule(name: name, type: type, value: value);
    await (_db.update(_db.discounts)..where((d) => d.id.equals(id))).write(
      DiscountsCompanion(
        name: Value(name.trim()),
        type: Value(type),
        value: Value(value),
        allowStaff: Value(allowStaff),
        isActive: Value(isActive),
      ),
    );
  }

  Future<void> toggleDiscountActive(int id, bool isActive) async {
    await (_db.update(_db.discounts)..where((d) => d.id.equals(id))).write(
      DiscountsCompanion(isActive: Value(isActive)),
    );
  }

  Future<void> deleteDiscount(int id) async {
    final used = await (_db.select(_db.transactions)
          ..where((t) => t.discountId.equals(id))
          ..limit(1))
        .get();
    if (used.isNotEmpty) {
      throw DiscountException(
        'Diskon sudah pernah dipakai pada transaksi. Nonaktifkan diskon alih-alih menghapus permanen.',
      );
    }
    await (_db.delete(_db.discounts)..where((d) => d.id.equals(id))).go();
  }
}

final discountRepositoryProvider = Provider<DiscountRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return DiscountRepository(db);
});
