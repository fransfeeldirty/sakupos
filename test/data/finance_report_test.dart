import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seporsi_mini_pos/core/widgets/order_type_toggle.dart';
import 'package:seporsi_mini_pos/data/db/app_database.dart';
import 'package:seporsi_mini_pos/data/repositories/auth_repository.dart';
import 'package:seporsi_mini_pos/data/repositories/catalog_repository.dart';
import 'package:seporsi_mini_pos/data/repositories/finance_repository.dart';
import 'package:seporsi_mini_pos/data/repositories/pos_repository.dart';

import '../test_helpers.dart';

void main() {
  late AppDatabase db;
  late PosRepository posRepo;
  late FinanceRepository financeRepo;
  late CatalogRepository catalogRepo;
  late AuthRepository authRepo;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    posRepo = PosRepository(db);
    financeRepo = FinanceRepository(db);
    catalogRepo = CatalogRepository(db);
    authRepo = AuthRepository(db);
    await seedTestFixtures(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('aggregates income, expenses, net profit, and Cash/QRIS & DineIn/Online breakdown (FR-CMS-05)', () async {
    final admin = (await authRepo.verifyPinLogin('123456'))!;
    final products = await catalogRepo.watchProducts().first;
    final kopi =
        products.firstWhere((p) => p.product.name == 'Kopi Susu Seporsi');
    final matcha = products.firstWhere((p) => p.product.name == 'Matcha Latte');

    final day = DateTime(2026, 12, 4, 14, 0);

    // Tx 1: Dine In + Cash = 2 x 18000 = 36000, discount 10% (3600) => 32400
    await posRepo.checkout(
      userId: admin.id,
      cashierName: admin.name,
      orderType: OrderType.dineIn,
      paymentMethod: 'cash',
      items: [
        CheckoutLineInput(
          itemType: 'product',
          refId: kopi.product.id,
          itemName: kopi.product.name,
          unitPrice: 18000,
          qty: 2,
        ),
      ],
      discountType: 'percent',
      discountValue: 10,
      cashReceived: 40000,
      timestamp: day,
    );

    // Tx 2: Online + QRIS = 1 x 26000 = 26000
    await posRepo.checkout(
      userId: admin.id,
      cashierName: admin.name,
      orderType: OrderType.online,
      paymentMethod: 'qris',
      items: [
        CheckoutLineInput(
          itemType: 'product',
          refId: matcha.product.id,
          itemName: matcha.product.name,
          unitPrice: 26000,
          qty: 1,
        ),
      ],
      cashReceived: 26000,
      timestamp: day.add(const Duration(hours: 1)),
    );

    // Out-of-range transaction (previous month) should be excluded
    await posRepo.checkout(
      userId: admin.id,
      cashierName: admin.name,
      orderType: OrderType.dineIn,
      paymentMethod: 'cash',
      items: [
        CheckoutLineInput(
          itemType: 'product',
          refId: kopi.product.id,
          itemName: kopi.product.name,
          unitPrice: 18000,
          qty: 1,
        ),
      ],
      cashReceived: 20000,
      timestamp: DateTime(2026, 11, 1, 9, 0),
    );

    // Expenses on target day: 15000 + 5000 = 20000
    await financeRepo.createExpense(
      userId: admin.id,
      expenseDate: '2026-12-04',
      category: 'Bahan Baku',
      amount: 15000,
      note: 'Susu segar',
    );
    await financeRepo.createExpense(
      userId: admin.id,
      expenseDate: '2026-12-04',
      category: 'Packaging',
      amount: 5000,
      note: 'Cup & sedotan',
    );

    final report = await financeRepo.getReport(
      startDate: DateTime(2026, 12, 4),
      endDate: DateTime(2026, 12, 4),
    );

    expect(report.transactionCount, 2);
    expect(report.totalIncome, 58400); // 32400 + 26000
    expect(report.totalExpenses, 20000);
    expect(report.netProfit, 38400); // 58400 - 20000

    expect(report.cashAmount, 32400);
    expect(report.cashCount, 1);
    expect(report.qrisAmount, 26000);
    expect(report.qrisCount, 1);

    expect(report.dineInAmount, 32400);
    expect(report.dineInCount, 1);
    expect(report.onlineAmount, 26000);
    expect(report.onlineCount, 1);
    expect(report.voidedCount, 0);

    // Void the QRIS Online transaction (26000) -> must be excluded from income & breakdowns
    final qrisTx = report.transactions
        .firstWhere((t) => t.paymentMethod == 'qris');
    await posRepo.voidTransaction(
      transactionId: qrisTx.id,
      voidedByUserId: admin.id,
      voidedByName: admin.name,
      reason: 'Pelanggan batal',
      restoreStock: true,
    );

    final reportAfterVoid = await financeRepo.getReport(
      startDate: DateTime(2026, 12, 4),
      endDate: DateTime(2026, 12, 4),
    );
    expect(reportAfterVoid.transactionCount, 1);
    expect(reportAfterVoid.voidedCount, 1);
    expect(reportAfterVoid.voidedAmount, 26000);
    expect(reportAfterVoid.totalIncome, 32400);
    expect(reportAfterVoid.netProfit, 12400); // 32400 - 20000
    expect(reportAfterVoid.qrisAmount, 0);
    expect(reportAfterVoid.onlineAmount, 0);
    // Ledger still retains both transactions for audit trail
    expect(reportAfterVoid.transactions.length, 2);
  });
}
