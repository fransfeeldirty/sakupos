import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/date_formatter.dart';
import '../../core/widgets/order_type_toggle.dart';
import '../db/app_database.dart';
import 'discount_repository.dart';

class InsufficientStockException implements Exception {
  InsufficientStockException(this.message);
  final String message;

  @override
  String toString() => message;
}

class CheckoutException implements Exception {
  CheckoutException(this.message);
  final String message;

  @override
  String toString() => message;
}

class CheckoutLineInput {
  const CheckoutLineInput({
    required this.itemType, // 'product' | 'bundle'
    required this.refId,
    required this.itemName,
    required this.unitPrice,
    required this.qty,
  });

  final String itemType;
  final int refId;
  final String itemName;
  final int unitPrice;
  final int qty;

  int get lineTotal => unitPrice * qty;
}

class PosRepository {
  PosRepository(this._db);

  final AppDatabase _db;

  /// Generates a preview invoice number (not reserved until checkout transaction).
  Future<String> previewNextInvoiceNo({DateTime? now}) async {
    return _generateNextInvoiceNo(now ?? DateTime.now());
  }

  Future<String> _generateNextInvoiceNo(DateTime now) async {
    final prefixRow = await (_db.select(_db.appSettings)
          ..where((s) => s.key.equals('invoice_prefix')))
        .getSingleOrNull();
    final prefix =
        (prefixRow != null && prefixRow.value.trim().isNotEmpty)
            ? prefixRow.value.trim()
            : 'INV';
    final datePart = toCompactDate(now);
    final likePrefix = '$prefix-$datePart-';

    final existing = await (_db.select(_db.transactions)
          ..where((t) => t.invoiceNo.like('$likePrefix%'))
          ..orderBy([
            (t) => OrderingTerm(expression: t.invoiceNo, mode: OrderingMode.desc),
          ])
          ..limit(1))
        .getSingleOrNull();

    var nextSeq = 1;
    if (existing != null && existing.invoiceNo.startsWith(likePrefix)) {
      final suffix = existing.invoiceNo.substring(likePrefix.length);
      final parsed = int.tryParse(suffix);
      if (parsed != null) {
        nextSeq = parsed + 1;
      }
    }
    return '$likePrefix${nextSeq.toString().padLeft(3, '0')}';
  }

  /// Executes FR-PAY-03 Atomic ACID Checkout in a single SQLite transaction:
  /// 1. Compute combined required stock per product_id (single items + bundle components).
  /// 2. Re-validate available stock for all required products (rollback if insufficient).
  /// 3. Generate unique daily invoice number `INV-YYYYMMDD-NNN`.
  /// 4. Insert header into `transactions`.
  /// 5. Batch insert snapshot lines into `transaction_items`.
  /// 6. Decrement `products.stock` atomically for each affected product.
  Future<Transaction> checkout({
    required int userId,
    required String cashierName,
    required OrderType orderType,
    required String paymentMethod, // 'cash' | 'qris'
    required List<CheckoutLineInput> items,
    int? discountId,
    String discountType = 'none', // 'none' | 'percent' | 'fixed'
    int discountValue = 0,
    required int cashReceived,
    DateTime? timestamp,
  }) async {
    if (items.isEmpty) {
      throw CheckoutException('Keranjang belanja masih kosong.');
    }
    if (paymentMethod != 'cash' && paymentMethod != 'qris') {
      throw CheckoutException('Metode pembayaran tidak valid.');
    }

    final subtotal = items.fold<int>(0, (sum, item) => sum + item.lineTotal);
    final discountError = DiscountCalculator.validate(
      subtotal: subtotal,
      type: discountType,
      value: discountValue,
    );
    if (discountError != null) {
      throw CheckoutException('Diskon tidak valid: $discountError');
    }

    final discountAmount = DiscountCalculator.calculateAmount(
      subtotal: subtotal,
      type: discountType,
      value: discountValue,
    );
    final totalAmount = subtotal - discountAmount;

    final int finalCashReceived;
    final int changeAmount;
    if (paymentMethod == 'cash') {
      if (cashReceived < totalAmount) {
        throw CheckoutException('Uang diterima kurang dari total tagihan.');
      }
      finalCashReceived = cashReceived;
      changeAmount = cashReceived - totalAmount;
    } else {
      finalCashReceived = totalAmount;
      changeAmount = 0;
    }

    final now = timestamp ?? DateTime.now();

    return _db.transaction(() async {
      // 1. Aggregate total stock needed per product_id across single products + bundle components
      final requiredByProductId = <int, int>{};

      for (final line in items) {
        if (line.qty <= 0) {
          throw CheckoutException('Jumlah item harus lebih dari 0.');
        }
        if (line.itemType == 'product') {
          requiredByProductId[line.refId] =
              (requiredByProductId[line.refId] ?? 0) + line.qty;
        } else if (line.itemType == 'bundle') {
          final bundle = await (_db.select(_db.bundles)
                ..where((b) => b.id.equals(line.refId)))
              .getSingleOrNull();
          if (bundle == null || !bundle.isActive) {
            throw InsufficientStockException(
              'Paket bundling "${line.itemName}" sudah tidak aktif.',
            );
          }
          final components = await (_db.select(_db.bundleItems)
                ..where((bi) => bi.bundleId.equals(line.refId)))
              .get();
          if (components.isEmpty) {
            throw InsufficientStockException(
              'Paket bundling "${line.itemName}" tidak memiliki komponen.',
            );
          }
          for (final comp in components) {
            final need = comp.qty * line.qty;
            requiredByProductId[comp.productId] =
                (requiredByProductId[comp.productId] ?? 0) + need;
          }
        } else {
          throw CheckoutException('Tipe item tidak dikenal: ${line.itemType}');
        }
      }

      // 2. Verify stock availability for every affected product
      final productIds = requiredByProductId.keys.toList();
      final dbProducts = await (_db.select(_db.products)
            ..where((p) => p.id.isIn(productIds)))
          .get();
      final productById = {for (final p in dbProducts) p.id: p};

      for (final entry in requiredByProductId.entries) {
        final product = productById[entry.key];
        if (product == null || !product.isActive) {
          throw InsufficientStockException(
            'Produk tidak tersedia atau sudah dinonaktifkan.',
          );
        }
        if (product.stock < entry.value) {
          throw InsufficientStockException(
            'Stok "${product.name}" tidak mencukupi (tersedia ${product.stock}, dibutuhkan ${entry.value}).',
          );
        }
      }

      // 3. Generate unique daily invoice number
      final invoiceNo = await _generateNextInvoiceNo(now);

      // 4. Insert transaction header
      final txId = await _db.into(_db.transactions).insert(
            TransactionsCompanion.insert(
              invoiceNo: invoiceNo,
              userId: userId,
              cashierName: cashierName,
              orderType: orderType.dbValue,
              paymentMethod: paymentMethod,
              subtotal: subtotal,
              discountId: Value(discountId),
              discountType: Value(discountType),
              discountValue: Value(discountValue),
              discountAmount: Value(discountAmount),
              totalAmount: totalAmount,
              cashReceived: Value(finalCashReceived),
              changeAmount: Value(changeAmount),
              createdAt: Value(now),
            ),
          );

      // 5. Batch insert snapshot transaction items
      await _db.batch((batch) {
        batch.insertAll(
          _db.transactionItems,
          items
              .map(
                (line) => TransactionItemsCompanion.insert(
                  transactionId: txId,
                  itemType: line.itemType,
                  refId: line.refId,
                  itemName: line.itemName,
                  unitPrice: line.unitPrice,
                  qty: line.qty,
                  lineTotal: line.lineTotal,
                ),
              )
              .toList(),
        );
      });

      // 6. Deduct stock for every affected product
      for (final entry in requiredByProductId.entries) {
        final current = productById[entry.key]!;
        final nextStock = current.stock - entry.value;
        await (_db.update(_db.products)..where((p) => p.id.equals(entry.key)))
            .write(
          ProductsCompanion(
            stock: Value(nextStock),
            updatedAt: Value(now),
          ),
        );
      }

      return (_db.select(_db.transactions)..where((t) => t.id.equals(txId)))
          .getSingle();
    });
  }

  /// Watches all transactions created today (newest first) for quick POS history & voiding.
  Stream<List<Transaction>> watchTodayTransactions({DateTime? now}) {
    final current = now ?? DateTime.now();
    final startOfDay = DateTime(current.year, current.month, current.day);
    final nextDay = startOfDay.add(const Duration(days: 1));
    return (_db.select(_db.transactions)
          ..where(
            (t) =>
                t.createdAt.isBiggerOrEqualValue(startOfDay) &
                t.createdAt.isSmallerThanValue(nextDay),
          )
          ..orderBy([
            (t) => OrderingTerm(expression: t.createdAt, mode: OrderingMode.desc),
          ]))
        .watch();
  }

  /// Atomically voids a completed transaction and optionally restores single & bundle component stock.
  Future<Transaction> voidTransaction({
    required int transactionId,
    required int voidedByUserId,
    required String voidedByName,
    required String reason,
    bool restoreStock = true,
    DateTime? timestamp,
  }) async {
    final trimmedReason = reason.trim();
    if (trimmedReason.isEmpty) {
      throw CheckoutException('Alasan pembatalan (void) wajib diisi.');
    }

    final now = timestamp ?? DateTime.now();

    return _db.transaction(() async {
      final tx = await (_db.select(_db.transactions)
            ..where((t) => t.id.equals(transactionId)))
          .getSingleOrNull();
      if (tx == null) {
        throw CheckoutException('Transaksi tidak ditemukan.');
      }
      if (tx.status == 'voided') {
        throw CheckoutException('Nota ${tx.invoiceNo} sudah berstatus VOID.');
      }

      // 1. Mark transaction as voided with full audit trail
      await (_db.update(_db.transactions)
            ..where((t) => t.id.equals(transactionId)))
          .write(
        TransactionsCompanion(
          status: const Value('voided'),
          voidedAt: Value(now),
          voidedByUserId: Value(voidedByUserId),
          voidedByName: Value(voidedByName),
          voidReason: Value(trimmedReason),
        ),
      );

      // 2. Optionally restore stock for single products and bundle components
      if (restoreStock) {
        final items = await (_db.select(_db.transactionItems)
              ..where((i) => i.transactionId.equals(transactionId)))
            .get();

        final restoreByProductId = <int, int>{};
        for (final line in items) {
          if (line.itemType == 'product') {
            restoreByProductId[line.refId] =
                (restoreByProductId[line.refId] ?? 0) + line.qty;
          } else if (line.itemType == 'bundle') {
            final components = await (_db.select(_db.bundleItems)
                  ..where((bi) => bi.bundleId.equals(line.refId)))
                .get();
            for (final comp in components) {
              restoreByProductId[comp.productId] =
                  (restoreByProductId[comp.productId] ?? 0) +
                      (comp.qty * line.qty);
            }
          }
        }

        if (restoreByProductId.isNotEmpty) {
          final dbProducts = await (_db.select(_db.products)
                ..where((p) => p.id.isIn(restoreByProductId.keys.toList())))
              .get();
          for (final product in dbProducts) {
            final addQty = restoreByProductId[product.id] ?? 0;
            if (addQty > 0) {
              await (_db.update(_db.products)
                    ..where((p) => p.id.equals(product.id)))
                  .write(
                ProductsCompanion(
                  stock: Value(product.stock + addQty),
                  updatedAt: Value(now),
                ),
              );
            }
          }
        }
      }

      return (_db.select(_db.transactions)
            ..where((t) => t.id.equals(transactionId)))
          .getSingle();
    });
  }
}

final posRepositoryProvider = Provider<PosRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return PosRepository(db);
});
