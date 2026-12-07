import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seporsi_mini_pos/core/widgets/order_type_toggle.dart';
import 'package:seporsi_mini_pos/data/db/app_database.dart';
import 'package:seporsi_mini_pos/data/repositories/auth_repository.dart';
import 'package:seporsi_mini_pos/data/repositories/catalog_repository.dart';
import 'package:seporsi_mini_pos/data/repositories/pos_repository.dart';
import 'package:seporsi_mini_pos/data/repositories/shift_repository.dart';

import '../test_helpers.dart';

void main() {
  late AppDatabase db;
  late ShiftRepository shiftRepo;
  late PosRepository posRepo;
  late CatalogRepository catalogRepo;
  late AuthRepository authRepo;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    shiftRepo = ShiftRepository(db);
    posRepo = PosRepository(db);
    catalogRepo = CatalogRepository(db);
    authRepo = AuthRepository(db);
    await seedTestFixtures(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('openShift creates active shift and blocks opening a second concurrent shift', () async {
    final admin = (await authRepo.verifyPinLogin('123456'))!;

    expect(await shiftRepo.getActiveShift(), isNull);

    final opened = await shiftRepo.openShift(
      userId: admin.id,
      userName: admin.name,
      openingCash: 200000,
      note: 'Shift pagi',
    );
    expect(opened.status, 'open');
    expect(opened.openingCash, 200000);
    expect(opened.openingNote, 'Shift pagi');

    await expectLater(
      () => shiftRepo.openShift(
        userId: admin.id,
        userName: admin.name,
        openingCash: 100000,
      ),
      throwsA(isA<ShiftException>()),
    );
  });

  test('closeShift aggregates Cash, QRIS, Void, expectedCash, and cashDifference accurately', () async {
    final admin = (await authRepo.verifyPinLogin('123456'))!;
    final products = await catalogRepo.watchProducts().first;
    final muffin = products.firstWhere((p) => p.product.name == 'Choco Muffin'); // 12000

    final shift = await shiftRepo.openShift(
      userId: admin.id,
      userName: admin.name,
      openingCash: 200000,
    );

    // 1. Cash sale: 2 x 12.000 = 24.000
    await posRepo.checkout(
      userId: admin.id,
      cashierName: admin.name,
      orderType: OrderType.dineIn,
      paymentMethod: 'cash',
      items: [
        CheckoutLineInput(
          itemType: 'product',
          refId: muffin.product.id,
          itemName: muffin.product.name,
          unitPrice: 12000,
          qty: 2,
        ),
      ],
      cashReceived: 30000,
    );

    // 2. QRIS sale: 1 x 12.000 = 12.000 (must NOT inflate expected cash drawer)
    await posRepo.checkout(
      userId: admin.id,
      cashierName: admin.name,
      orderType: OrderType.online,
      paymentMethod: 'qris',
      items: [
        CheckoutLineInput(
          itemType: 'product',
          refId: muffin.product.id,
          itemName: muffin.product.name,
          unitPrice: 12000,
          qty: 1,
        ),
      ],
      cashReceived: 12000,
    );

    // 3. Voided Cash sale: 1 x 12.000 (must NOT count in cashSales / expectedCash)
    final voidedTx = await posRepo.checkout(
      userId: admin.id,
      cashierName: admin.name,
      orderType: OrderType.dineIn,
      paymentMethod: 'cash',
      items: [
        CheckoutLineInput(
          itemType: 'product',
          refId: muffin.product.id,
          itemName: muffin.product.name,
          unitPrice: 12000,
          qty: 1,
        ),
      ],
      cashReceived: 12000,
    );
    await posRepo.voidTransaction(
      transactionId: voidedTx.id,
      voidedByUserId: admin.id,
      voidedByName: admin.name,
      reason: 'Batal',
      restoreStock: true,
    );

    // Expected cash = 200.000 + 24.000 = 224.000
    // Actual cash counted = 220.000 -> difference = -4.000 (kurang)
    final closed = await shiftRepo.closeShift(
      shiftId: shift.id,
      closedByUserId: admin.id,
      closedByName: admin.name,
      actualCash: 220000,
      note: 'Selisih kembalian',
    );

    expect(closed.status, 'closed');
    expect(closed.cashSales, 24000);
    expect(closed.qrisSales, 12000);
    expect(closed.transactionCount, 2);
    expect(closed.voidCount, 1);
    expect(closed.voidAmount, 12000);
    expect(closed.expectedCash, 224000);
    expect(closed.actualCash, 220000);
    expect(closed.cashDifference, -4000);
    expect(await shiftRepo.getActiveShift(), isNull);

    // Double close rejected
    await expectLater(
      () => shiftRepo.closeShift(
        shiftId: shift.id,
        closedByUserId: admin.id,
        closedByName: admin.name,
        actualCash: 224000,
      ),
      throwsA(isA<ShiftException>()),
    );
  });
}
