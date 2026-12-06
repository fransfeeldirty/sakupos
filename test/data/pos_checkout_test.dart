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
  test('fresh install contains ONLY 1 superadmin user and zero dummy data', () async {
    final freshDb = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(freshDb.close);

    final users = await freshDb.select(freshDb.users).get();
    final categories = await freshDb.select(freshDb.categories).get();
    final products = await freshDb.select(freshDb.products).get();
    final bundles = await freshDb.select(freshDb.bundles).get();
    final discounts = await freshDb.select(freshDb.discounts).get();

    expect(users.length, 1);
    expect(users.single.name, 'Sony Dewantara');
    expect(users.single.role, 'admin');
    expect(users.single.isActive, isTrue);
    expect(categories, isEmpty);
    expect(products, isEmpty);
    expect(bundles, isEmpty);
    expect(discounts, isEmpty);
  });

  late AppDatabase db;
  late PosRepository posRepo;
  late CatalogRepository catalogRepo;
  late AuthRepository authRepo;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    posRepo = PosRepository(db);
    catalogRepo = CatalogRepository(db);
    authRepo = AuthRepository(db);
    await seedTestFixtures(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('Atomic Checkout & Stock Integrity (FR-PAY-03 & FR-POS-04)', () {
    test('deducts single product and bundle component stock atomically', () async {
      final admin = await authRepo.verifyPinLogin('123456');
      expect(admin, isNotNull);

      final productsBefore = await catalogRepo.watchProducts().first;
      final muffinBefore =
          productsBefore.firstWhere((p) => p.product.name == 'Choco Muffin');
      final americanoBefore =
          productsBefore.firstWhere((p) => p.product.name == 'Americano Iced');
      expect(muffinBefore.product.stock, 10);
      expect(americanoBefore.product.stock, 18);

      final bundles = await catalogRepo.watchBundles().first;
      final paketPagi =
          bundles.firstWhere((b) => b.bundle.name == 'Paket Hemat Pagi');
      expect(paketPagi.effectiveStock, 10); // min(10/1, 18/1) = 10

      // Cart contains 1x Choco Muffin (12000) + 2x Paket Hemat Pagi (2 x 10000 = 20000)
      // Combined Choco Muffin required = 1 + 2 = 3; Americano required = 2.
      final tx = await posRepo.checkout(
        userId: admin!.id,
        cashierName: admin.name,
        orderType: OrderType.dineIn,
        paymentMethod: 'cash',
        items: [
          CheckoutLineInput(
            itemType: 'product',
            refId: muffinBefore.product.id,
            itemName: muffinBefore.product.name,
            unitPrice: 12000,
            qty: 1,
          ),
          CheckoutLineInput(
            itemType: 'bundle',
            refId: paketPagi.bundle.id,
            itemName: paketPagi.bundle.name,
            unitPrice: 10000,
            qty: 2,
          ),
        ],
        cashReceived: 50000,
        timestamp: DateTime(2026, 12, 4, 10, 30),
      );

      expect(tx.invoiceNo, 'INV-20261204-001');
      expect(tx.subtotal, 32000);
      expect(tx.totalAmount, 32000);
      expect(tx.cashReceived, 50000);
      expect(tx.changeAmount, 18000);

      final productsAfter = await catalogRepo.watchProducts().first;
      final muffinAfter =
          productsAfter.firstWhere((p) => p.product.name == 'Choco Muffin');
      final americanoAfter =
          productsAfter.firstWhere((p) => p.product.name == 'Americano Iced');

      expect(muffinAfter.product.stock, 7); // 10 - 3
      expect(americanoAfter.product.stock, 16); // 18 - 2

      // Second transaction increments daily invoice sequence
      final tx2 = await posRepo.checkout(
        userId: admin.id,
        cashierName: admin.name,
        orderType: OrderType.online,
        paymentMethod: 'qris',
        items: [
          CheckoutLineInput(
            itemType: 'product',
            refId: muffinAfter.product.id,
            itemName: muffinAfter.product.name,
            unitPrice: 15000,
            qty: 1,
          ),
        ],
        cashReceived: 15000,
        timestamp: DateTime(2026, 12, 4, 11, 0),
      );
      expect(tx2.invoiceNo, 'INV-20261204-002');
      expect(tx2.orderType, 'online');
      expect(tx2.paymentMethod, 'qris');
      expect(tx2.changeAmount, 0);
    });

    test('rolls back entire transaction when combined single + bundle stock overflows', () async {
      final staff = await authRepo.verifyPinLogin('654321');
      expect(staff, isNotNull);

      final products = await catalogRepo.watchProducts().first;
      final muffin =
          products.firstWhere((p) => p.product.name == 'Choco Muffin'); // stock 10
      final americano =
          products.firstWhere((p) => p.product.name == 'Americano Iced'); // stock 18
      final bundles = await catalogRepo.watchBundles().first;
      final paketPagi =
          bundles.firstWhere((b) => b.bundle.name == 'Paket Hemat Pagi');

      // 6x Choco Muffin + 5x Paket Hemat Pagi = 11 Choco Muffins needed (> 10!)
      await expectLater(
        () => posRepo.checkout(
          userId: staff!.id,
          cashierName: staff.name,
          orderType: OrderType.dineIn,
          paymentMethod: 'cash',
          items: [
            CheckoutLineInput(
              itemType: 'product',
              refId: muffin.product.id,
              itemName: muffin.product.name,
              unitPrice: 12000,
              qty: 6,
            ),
            CheckoutLineInput(
              itemType: 'bundle',
              refId: paketPagi.bundle.id,
              itemName: paketPagi.bundle.name,
              unitPrice: 10000,
              qty: 5,
            ),
          ],
          cashReceived: 200000,
        ),
        throwsA(isA<InsufficientStockException>()),
      );

      // Verify zero partial deduction and zero transaction rows
      final productsAfter = await catalogRepo.watchProducts().first;
      expect(
        productsAfter.firstWhere((p) => p.product.id == muffin.product.id).product.stock,
        10,
      );
      expect(
        productsAfter.firstWhere((p) => p.product.id == americano.product.id).product.stock,
        18,
      );
      final txs = await db.select(db.transactions).get();
      expect(txs, isEmpty);
    });

    test('protects unique active PIN and last active System Admin (FR-CMS-06)', () async {
      // Duplicate PIN with seeded Rina (123456) must fail
      await expectLater(
        () => authRepo.createUser(
          name: 'Duplicate',
          role: 'staff',
          pin: '123456',
        ),
        throwsA(isA<AuthException>()),
      );

      // Deactivating last active admin (Rina) must fail
      final rina = await authRepo.verifyPinLogin('123456');
      expect(rina, isNotNull);
      await expectLater(
        () => authRepo.toggleUserActive(rina!.id, false),
        throwsA(isA<AuthException>()),
      );

      // Demoting last active admin to staff must fail
      await expectLater(
        () => authRepo.updateUser(
          id: rina!.id,
          name: rina.name,
          role: 'staff',
          isActive: true,
        ),
        throwsA(isA<AuthException>()),
      );
    });

    test('voidTransaction restores single + bundle stock atomically and prevents double-void', () async {
      final admin = (await authRepo.verifyPinLogin('123456'))!;
      final products = await catalogRepo.watchProducts().first;
      final muffin =
          products.firstWhere((p) => p.product.name == 'Choco Muffin'); // stock 10
      final americano =
          products.firstWhere((p) => p.product.name == 'Americano Iced'); // stock 18
      final bundles = await catalogRepo.watchBundles().first;
      final paketPagi =
          bundles.firstWhere((b) => b.bundle.name == 'Paket Hemat Pagi');

      // Checkout 1x Choco Muffin + 2x Paket Hemat Pagi -> muffin 10->7, americano 18->16
      final tx = await posRepo.checkout(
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
          CheckoutLineInput(
            itemType: 'bundle',
            refId: paketPagi.bundle.id,
            itemName: paketPagi.bundle.name,
            unitPrice: 10000,
            qty: 2,
          ),
        ],
        cashReceived: 40000,
      );

      // Void with restoreStock = true
      final voided = await posRepo.voidTransaction(
        transactionId: tx.id,
        voidedByUserId: admin.id,
        voidedByName: admin.name,
        reason: 'Salah input menu',
        restoreStock: true,
      );

      expect(voided.status, 'voided');
      expect(voided.voidedByUserId, admin.id);
      expect(voided.voidedByName, admin.name);
      expect(voided.voidReason, 'Salah input menu');
      expect(voided.voidedAt, isNotNull);

      final afterVoid = await catalogRepo.watchProducts().first;
      expect(
        afterVoid.firstWhere((p) => p.product.id == muffin.product.id).product.stock,
        10,
      );
      expect(
        afterVoid.firstWhere((p) => p.product.id == americano.product.id).product.stock,
        18,
      );

      // Double-void must be rejected so stock cannot be inflated
      await expectLater(
        () => posRepo.voidTransaction(
          transactionId: tx.id,
          voidedByUserId: admin.id,
          voidedByName: admin.name,
          reason: 'Coba void dua kali',
          restoreStock: true,
        ),
        throwsA(isA<CheckoutException>()),
      );
    });

    test('voidTransaction with restoreStock = false keeps stock deducted', () async {
      final admin = (await authRepo.verifyPinLogin('123456'))!;
      final products = await catalogRepo.watchProducts().first;
      final muffin =
          products.firstWhere((p) => p.product.name == 'Choco Muffin'); // stock 10

      final tx = await posRepo.checkout(
        userId: admin.id,
        cashierName: admin.name,
        orderType: OrderType.dineIn,
        paymentMethod: 'qris',
        items: [
          CheckoutLineInput(
            itemType: 'product',
            refId: muffin.product.id,
            itemName: muffin.product.name,
            unitPrice: 12000,
            qty: 2,
          ),
        ],
        cashReceived: 24000,
      );

      final voided = await posRepo.voidTransaction(
        transactionId: tx.id,
        voidedByUserId: admin.id,
        voidedByName: admin.name,
        reason: 'Produk sudah dibuat lalu tumpah',
        restoreStock: false,
      );
      expect(voided.status, 'voided');

      final afterVoid = await catalogRepo.watchProducts().first;
      expect(
        afterVoid.firstWhere((p) => p.product.id == muffin.product.id).product.stock,
        8,
      );
    });

    test('BrandSettings parses custom store name, monogram, slug, and invoice prefix', () {
      final defaultBrand = BrandSettings.fromMap(const {});
      expect(defaultBrand.storeName, 'Kafe Seporsi');
      expect(defaultBrand.usesDefaultSeporsiLogo, isTrue);
      expect(defaultBrand.invoicePrefix, 'INV');

      final customBrand = BrandSettings.fromMap(const {
        'store_name': 'Kedai Kopi Nusantara',
        'store_tagline': 'Roastery & Bakery',
        'invoice_prefix': 'KKN',
      });
      expect(customBrand.storeName, 'Kedai Kopi Nusantara');
      expect(customBrand.storeTagline, 'Roastery & Bakery');
      expect(customBrand.usesDefaultSeporsiLogo, isFalse);
      expect(customBrand.monogram, 'KK');
      expect(customBrand.fileSlug, 'kedai_kopi_nusantara');
      expect(customBrand.invoicePrefix, 'KKN');
    });
  });
}
