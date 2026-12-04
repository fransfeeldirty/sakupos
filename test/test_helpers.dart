import 'package:drift/drift.dart';
import 'package:seporsi_mini_pos/core/utils/pin_hasher.dart';
import 'package:seporsi_mini_pos/data/db/app_database.dart';

/// Populates sample staff, categories, products, bundles, and discounts
/// strictly for automated tests (never included in production builds).
Future<void> seedTestFixtures(AppDatabase db) async {
  // Ensure default superadmin & settings are created first
  await db.select(db.users).get();

  await db.transaction(() async {
    final budiSalt = PinHasher.generateSalt();
    await db.into(db.users).insert(
          UsersCompanion.insert(
            name: 'Budi',
            role: 'staff',
            pinSalt: budiSalt,
            pinHash: PinHasher.hashPin('654321', budiSalt),
            isActive: const Value(true),
          ),
        );

    final kueId = await db.into(db.categories).insert(
          CategoriesCompanion.insert(
            name: 'Kue',
            sortOrder: const Value(1),
            isActive: const Value(true),
          ),
        );
    final minumanId = await db.into(db.categories).insert(
          CategoriesCompanion.insert(
            name: 'Minuman',
            sortOrder: const Value(2),
            isActive: const Value(true),
          ),
        );

    final chocoMuffinId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            categoryId: kueId,
            name: 'Choco Muffin',
            description: const Value('Muffin cokelat lembut panggang harian'),
            priceDineIn: 12000,
            priceOnline: 15000,
            stock: const Value(10),
            isActive: const Value(true),
          ),
        );
    final americanoId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            categoryId: minumanId,
            name: 'Americano Iced',
            description: const Value('Double espresso arabika dengan es'),
            priceDineIn: 14000,
            priceOnline: 18000,
            stock: const Value(18),
            isActive: const Value(true),
          ),
        );
    final kopiSusuId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            categoryId: minumanId,
            name: 'Kopi Susu Seporsi',
            description: const Value('Espresso, susu segar, dan gula aren'),
            priceDineIn: 18000,
            priceOnline: 22000,
            stock: const Value(24),
            isActive: const Value(true),
          ),
        );
    final croissantId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            categoryId: kueId,
            name: 'Croissant Butter',
            description: const Value('Pastry berlapis renyah mentega murni'),
            priceDineIn: 16000,
            priceOnline: 20000,
            stock: const Value(6),
            isActive: const Value(true),
          ),
        );
    await db.into(db.products).insert(
          ProductsCompanion.insert(
            categoryId: minumanId,
            name: 'Matcha Latte',
            description: const Value('Uji matcha Jepang dengan susu creamy'),
            priceDineIn: 22000,
            priceOnline: 26000,
            stock: const Value(12),
            isActive: const Value(true),
          ),
        );

    final paketPagiId = await db.into(db.bundles).insert(
          BundlesCompanion.insert(
            name: 'Paket Hemat Pagi',
            priceDineIn: 10000,
            priceOnline: 13000,
            isActive: const Value(true),
          ),
        );
    await db.batch((batch) {
      batch.insertAll(db.bundleItems, [
        BundleItemsCompanion.insert(
          bundleId: paketPagiId,
          productId: chocoMuffinId,
          qty: const Value(1),
        ),
        BundleItemsCompanion.insert(
          bundleId: paketPagiId,
          productId: americanoId,
          qty: const Value(1),
        ),
      ]);
    });

    final paketSoreId = await db.into(db.bundles).insert(
          BundlesCompanion.insert(
            name: 'Paket Kopi Sore',
            priceDineIn: 25000,
            priceOnline: 29000,
            isActive: const Value(true),
          ),
        );
    await db.batch((batch) {
      batch.insertAll(db.bundleItems, [
        BundleItemsCompanion.insert(
          bundleId: paketSoreId,
          productId: croissantId,
          qty: const Value(1),
        ),
        BundleItemsCompanion.insert(
          bundleId: paketSoreId,
          productId: kopiSusuId,
          qty: const Value(1),
        ),
      ]);
    });

    await db.batch((batch) {
      batch.insertAll(db.discounts, [
        DiscountsCompanion.insert(
          name: 'Promo Pagi',
          type: 'percent',
          value: 10,
          allowStaff: const Value(true),
          isActive: const Value(true),
        ),
        DiscountsCompanion.insert(
          name: 'Diskon Member',
          type: 'fixed',
          value: 5000,
          allowStaff: const Value(true),
          isActive: const Value(true),
        ),
        DiscountsCompanion.insert(
          name: 'Diskon Karyawan',
          type: 'percent',
          value: 20,
          allowStaff: const Value(false),
          isActive: const Value(true),
        ),
      ]);
    });
  });
}
