import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seporsi_mini_pos/core/widgets/order_type_toggle.dart';
import 'package:seporsi_mini_pos/data/db/app_database.dart';
import 'package:seporsi_mini_pos/data/repositories/auth_repository.dart';
import 'package:seporsi_mini_pos/data/repositories/backup_repository.dart';
import 'package:seporsi_mini_pos/data/repositories/catalog_repository.dart';
import 'package:seporsi_mini_pos/data/repositories/pos_repository.dart';

import '../test_helpers.dart';

void main() {
  group('CSV Formula Injection Sanitization', () {
    test('neutralizes leading formula triggers while preserving safe text', () {
      expect(sanitizeCsvCell('=CMD|\' /C calc\'!A0'), "'=CMD|' /C calc'!A0");
      expect(sanitizeCsvCell('+SUM(A1:A2)'), "'+SUM(A1:A2)");
      expect(sanitizeCsvCell('-2+3'), "'-2+3");
      expect(sanitizeCsvCell('@HYPERLINK("http://evil")'),
          '"\'@HYPERLINK(""http://evil"")"');
      expect(sanitizeCsvCell('Normal, Note'), '"Normal, Note"');
      expect(sanitizeCsvCell('Kopi Susu'), 'Kopi Susu');
    });
  });

  group('Daily Invoice Sequence beyond 999', () {
    test('increments cleanly from 999 to 1000 and 1001 without UNIQUE collision', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await seedTestFixtures(db);

      final authRepo = AuthRepository(db);
      final catalogRepo = CatalogRepository(db);
      final posRepo = PosRepository(db);

      final admin = (await authRepo.verifyPinLogin('123456'))!;
      final muffin = (await catalogRepo.watchProducts().first)
          .firstWhere((p) => p.product.name == 'Choco Muffin')
          .product;
      final txTime = DateTime(2026, 12, 7, 12, 0);

      // Seed existing transaction #999 for the same day
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              invoiceNo: 'INV-20261207-999',
              userId: admin.id,
              cashierName: admin.name,
              orderType: 'dine_in',
              paymentMethod: 'cash',
              subtotal: 12000,
              totalAmount: 12000,
              cashReceived: const Value(12000),
              changeAmount: const Value(0),
              createdAt: Value(txTime),
            ),
          );

      final tx1000 = await posRepo.checkout(
        userId: admin.id,
        cashierName: admin.name,
        orderType: OrderType.dineIn,
        paymentMethod: 'cash',
        items: [
          CheckoutLineInput(
            itemType: 'product',
            refId: muffin.id,
            itemName: muffin.name,
            unitPrice: 12000,
            qty: 1,
          ),
        ],
        cashReceived: 12000,
        timestamp: txTime,
      );
      expect(tx1000.invoiceNo, 'INV-20261207-1000');

      final tx1001 = await posRepo.checkout(
        userId: admin.id,
        cashierName: admin.name,
        orderType: OrderType.dineIn,
        paymentMethod: 'cash',
        items: [
          CheckoutLineInput(
            itemType: 'product',
            refId: muffin.id,
            itemName: muffin.name,
            unitPrice: 12000,
            qty: 1,
          ),
        ],
        cashReceived: 12000,
        timestamp: txTime,
      );
      expect(tx1001.invoiceNo, 'INV-20261207-1001');
    });
  });
}
