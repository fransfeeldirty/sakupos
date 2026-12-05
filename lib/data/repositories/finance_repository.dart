import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/date_formatter.dart';
import '../db/app_database.dart';

const List<String> kExpenseCategories = [
  'Bahan Baku',
  'Packaging',
  'Operasional',
  'Lainnya',
];

class FinanceException implements Exception {
  FinanceException(this.message);
  final String message;

  @override
  String toString() => message;
}

class ExpenseSummary {
  const ExpenseSummary({
    required this.todayTotal,
    required this.monthTotal,
    required this.todayCount,
    required this.monthCount,
  });

  final int todayTotal;
  final int monthTotal;
  final int todayCount;
  final int monthCount;
}

class FinancialReportData {
  const FinancialReportData({
    required this.totalIncome,
    required this.totalExpenses,
    required this.netProfit,
    required this.transactionCount,
    this.voidedCount = 0,
    this.voidedAmount = 0,
    required this.cashAmount,
    required this.qrisAmount,
    required this.cashCount,
    required this.qrisCount,
    required this.dineInAmount,
    required this.onlineAmount,
    required this.dineInCount,
    required this.onlineCount,
    required this.transactions,
    required this.expenses,
  });

  final int totalIncome;
  final int totalExpenses;
  final int netProfit;
  final int transactionCount;
  final int voidedCount;
  final int voidedAmount;

  final int cashAmount;
  final int qrisAmount;
  final int cashCount;
  final int qrisCount;

  final int dineInAmount;
  final int onlineAmount;
  final int dineInCount;
  final int onlineCount;

  final List<Transaction> transactions;
  final List<Expense> expenses;

  int percentOf(int part, int whole) {
    if (whole <= 0) return 0;
    return ((part * 100) / whole).round();
  }

  int get cashPercent => percentOf(cashAmount, totalIncome);
  int get qrisPercent => totalIncome <= 0 ? 0 : 100 - cashPercent;
  int get dineInPercent => percentOf(dineInAmount, totalIncome);
  int get onlinePercent => totalIncome <= 0 ? 0 : 100 - dineInPercent;
}

class FinanceRepository {
  FinanceRepository(this._db);

  final AppDatabase _db;

  // --- Expenses ---

  Stream<List<Expense>> watchExpenses({String? fromDate, String? toDate}) {
    final query = _db.select(_db.expenses);
    if (fromDate != null && toDate != null) {
      query.where(
        (e) =>
            e.expenseDate.isBiggerOrEqualValue(fromDate) &
            e.expenseDate.isSmallerOrEqualValue(toDate),
      );
    }
    query.orderBy([
      (e) => OrderingTerm(expression: e.expenseDate, mode: OrderingMode.desc),
      (e) => OrderingTerm(expression: e.createdAt, mode: OrderingMode.desc),
    ]);
    return query.watch();
  }

  Stream<ExpenseSummary> watchExpenseSummary({DateTime? now}) {
    final current = now ?? DateTime.now();
    final todayIso = toIsoDate(current);
    final monthStartIso = toIsoDate(DateTime(current.year, current.month, 1));
    final monthEndIso = toIsoDate(DateTime(current.year, current.month + 1, 0));

    return watchExpenses(fromDate: monthStartIso, toDate: monthEndIso).map((list) {
      var todayTotal = 0;
      var todayCount = 0;
      var monthTotal = 0;
      for (final e in list) {
        monthTotal += e.amount;
        if (e.expenseDate == todayIso) {
          todayTotal += e.amount;
          todayCount++;
        }
      }
      return ExpenseSummary(
        todayTotal: todayTotal,
        monthTotal: monthTotal,
        todayCount: todayCount,
        monthCount: list.length,
      );
    });
  }

  Future<int> createExpense({
    required int userId,
    required String expenseDate,
    required String category,
    required int amount,
    String note = '',
  }) async {
    if (tryParseIsoDate(expenseDate) == null) {
      throw FinanceException('Format tanggal harus YYYY-MM-DD.');
    }
    if (category.trim().isEmpty) {
      throw FinanceException('Kategori biaya wajib dipilih.');
    }
    if (amount <= 0) {
      throw FinanceException('Nominal pengeluaran harus lebih dari Rp 0.');
    }
    return _db.into(_db.expenses).insert(
          ExpensesCompanion.insert(
            userId: userId,
            expenseDate: expenseDate,
            category: category.trim(),
            amount: amount,
            note: Value(note.trim()),
            createdAt: Value(DateTime.now()),
          ),
        );
  }

  Future<void> updateExpense({
    required int id,
    required String expenseDate,
    required String category,
    required int amount,
    String note = '',
  }) async {
    if (tryParseIsoDate(expenseDate) == null) {
      throw FinanceException('Format tanggal harus YYYY-MM-DD.');
    }
    if (category.trim().isEmpty) {
      throw FinanceException('Kategori biaya wajib dipilih.');
    }
    if (amount <= 0) {
      throw FinanceException('Nominal pengeluaran harus lebih dari Rp 0.');
    }
    await (_db.update(_db.expenses)..where((e) => e.id.equals(id))).write(
      ExpensesCompanion(
        expenseDate: Value(expenseDate),
        category: Value(category.trim()),
        amount: Value(amount),
        note: Value(note.trim()),
      ),
    );
  }

  Future<void> deleteExpense(int id) async {
    await (_db.delete(_db.expenses)..where((e) => e.id.equals(id))).go();
  }

  // --- Financial Reports ---

  FinancialReportData _buildReport(
    List<Transaction> txs,
    List<Expense> expenses,
  ) {
    var totalIncome = 0;
    var completedCount = 0;
    var voidedCount = 0;
    var voidedAmount = 0;
    var cashAmount = 0;
    var qrisAmount = 0;
    var cashCount = 0;
    var qrisCount = 0;
    var dineInAmount = 0;
    var onlineAmount = 0;
    var dineInCount = 0;
    var onlineCount = 0;

    for (final tx in txs) {
      if (tx.status == 'voided') {
        voidedCount++;
        voidedAmount += tx.totalAmount;
        continue;
      }

      completedCount++;
      totalIncome += tx.totalAmount;
      if (tx.paymentMethod == 'cash') {
        cashAmount += tx.totalAmount;
        cashCount++;
      } else {
        qrisAmount += tx.totalAmount;
        qrisCount++;
      }

      if (tx.orderType == 'online') {
        onlineAmount += tx.totalAmount;
        onlineCount++;
      } else {
        dineInAmount += tx.totalAmount;
        dineInCount++;
      }
    }

    final totalExpenses = expenses.fold<int>(0, (sum, e) => sum + e.amount);

    return FinancialReportData(
      totalIncome: totalIncome,
      totalExpenses: totalExpenses,
      netProfit: totalIncome - totalExpenses,
      transactionCount: completedCount,
      voidedCount: voidedCount,
      voidedAmount: voidedAmount,
      cashAmount: cashAmount,
      qrisAmount: qrisAmount,
      cashCount: cashCount,
      qrisCount: qrisCount,
      dineInAmount: dineInAmount,
      onlineAmount: onlineAmount,
      dineInCount: dineInCount,
      onlineCount: onlineCount,
      transactions: txs,
      expenses: expenses,
    );
  }

  (DateTime, DateTime, String, String) _normalizeRange(
    DateTime startDate,
    DateTime endDate,
  ) {
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    final endExclusive =
        DateTime(endDate.year, endDate.month, endDate.day).add(
      const Duration(days: 1),
    );
    final startIso = toIsoDate(startDate);
    final endIso = toIsoDate(endDate);
    return (start, endExclusive, startIso, endIso);
  }

  Future<FinancialReportData> getReport({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final (start, endExclusive, startIso, endIso) =
        _normalizeRange(startDate, endDate);

    final txs = await (_db.select(_db.transactions)
          ..where(
            (t) =>
                t.createdAt.isBiggerOrEqualValue(start) &
                t.createdAt.isSmallerThanValue(endExclusive),
          )
          ..orderBy([
            (t) => OrderingTerm(expression: t.createdAt, mode: OrderingMode.desc),
          ]))
        .get();

    final exps = await (_db.select(_db.expenses)
          ..where(
            (e) =>
                e.expenseDate.isBiggerOrEqualValue(startIso) &
                e.expenseDate.isSmallerOrEqualValue(endIso),
          )
          ..orderBy([
            (e) => OrderingTerm(expression: e.expenseDate, mode: OrderingMode.desc),
          ]))
        .get();

    return _buildReport(txs, exps);
  }

  Stream<FinancialReportData> watchReport({
    required DateTime startDate,
    required DateTime endDate,
  }) {
    final (start, endExclusive, startIso, endIso) =
        _normalizeRange(startDate, endDate);

    final txStream = (_db.select(_db.transactions)
          ..where(
            (t) =>
                t.createdAt.isBiggerOrEqualValue(start) &
                t.createdAt.isSmallerThanValue(endExclusive),
          )
          ..orderBy([
            (t) => OrderingTerm(expression: t.createdAt, mode: OrderingMode.desc),
          ]))
        .watch();

    final expStream = (_db.select(_db.expenses)
          ..where(
            (e) =>
                e.expenseDate.isBiggerOrEqualValue(startIso) &
                e.expenseDate.isSmallerOrEqualValue(endIso),
          )
          ..orderBy([
            (e) => OrderingTerm(expression: e.expenseDate, mode: OrderingMode.desc),
          ]))
        .watch();

    late StreamController<FinancialReportData> controller;
    List<Transaction>? latestTx;
    List<Expense>? latestExp;
    StreamSubscription<List<Transaction>>? subTx;
    StreamSubscription<List<Expense>>? subExp;

    void emitIfReady() {
      if (latestTx == null || latestExp == null) return;
      if (!controller.isClosed) {
        controller.add(_buildReport(latestTx!, latestExp!));
      }
    }

    controller = StreamController<FinancialReportData>(
      onListen: () {
        subTx = txStream.listen(
          (txs) {
            latestTx = txs;
            emitIfReady();
          },
          onError: controller.addError,
        );
        subExp = expStream.listen(
          (exps) {
            latestExp = exps;
            emitIfReady();
          },
          onError: controller.addError,
        );
      },
      onCancel: () async {
        await subTx?.cancel();
        await subExp?.cancel();
      },
    );

    return controller.stream;
  }

  Future<List<TransactionItem>> getTransactionItems(int transactionId) {
    return (_db.select(_db.transactionItems)
          ..where((i) => i.transactionId.equals(transactionId)))
        .get();
  }
}

final financeRepositoryProvider = Provider<FinanceRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return FinanceRepository(db);
});
