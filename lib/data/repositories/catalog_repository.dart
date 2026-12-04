import 'dart:async';
import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/order_type_toggle.dart';
import '../db/app_database.dart';

class CatalogException implements Exception {
  CatalogException(this.message);
  final String message;

  @override
  String toString() => message;
}

class ProductWithCategory {
  const ProductWithCategory({
    required this.product,
    required this.categoryName,
  });

  final Product product;
  final String categoryName;

  int priceFor(OrderType type) =>
      type == OrderType.online ? product.priceOnline : product.priceDineIn;
}

class BundleComponentView {
  const BundleComponentView({
    required this.bundleItem,
    required this.product,
  });

  final BundleItem bundleItem;
  final Product product;
}

class BundleWithComponents {
  const BundleWithComponents({
    required this.bundle,
    required this.components,
  });

  final Bundle bundle;
  final List<BundleComponentView> components;

  int priceFor(OrderType type) =>
      type == OrderType.online ? bundle.priceOnline : bundle.priceDineIn;

  /// Effective stock per FR-POS-04:
  /// min_i(floor(component_stock_i / component_qty_i))
  int get effectiveStock {
    if (components.isEmpty) return 0;
    int? minStock;
    for (final c in components) {
      if (!c.product.isActive || c.bundleItem.qty <= 0 || c.product.stock <= 0) {
        return 0;
      }
      final possible = c.product.stock ~/ c.bundleItem.qty;
      minStock = minStock == null ? possible : math.min(minStock, possible);
    }
    return minStock ?? 0;
  }

  /// Sum of normal component prices for the selected [OrderType].
  int normalPriceFor(OrderType type) {
    var total = 0;
    for (final c in components) {
      final unit =
          type == OrderType.online ? c.product.priceOnline : c.product.priceDineIn;
      total += unit * c.bundleItem.qty;
    }
    return total;
  }

  /// Savings = normalPrice - bundlePrice (can be 0 if bundle >= normal).
  int savingsFor(OrderType type) {
    final diff = normalPriceFor(type) - priceFor(type);
    return diff > 0 ? diff : 0;
  }

  String get componentSummary {
    return components
        .map((c) => '${c.bundleItem.qty}× ${c.product.name}')
        .join(' + ');
  }
}

class BundleComponentInput {
  const BundleComponentInput({
    required this.productId,
    required this.qty,
  });

  final int productId;
  final int qty;
}

class CatalogRepository {
  CatalogRepository(this._db);

  final AppDatabase _db;

  // --- Categories ---

  Stream<List<Category>> watchCategories({bool onlyActive = false}) {
    final query = _db.select(_db.categories);
    if (onlyActive) {
      query.where((c) => c.isActive.equals(true));
    }
    query.orderBy([
      (c) => OrderingTerm(expression: c.sortOrder),
      (c) => OrderingTerm(expression: c.name),
    ]);
    return query.watch();
  }

  Future<int> createCategory(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw CatalogException('Nama kategori wajib diisi.');
    }
    final existing = await (_db.select(_db.categories)
          ..where((c) => c.name.lower().equals(trimmed.toLowerCase())))
        .getSingleOrNull();
    if (existing != null) {
      throw CatalogException('Kategori "$trimmed" sudah ada.');
    }
    final all = await _db.select(_db.categories).get();
    final maxSort = all.fold<int>(0, (m, c) => math.max(m, c.sortOrder));
    return _db.into(_db.categories).insert(
          CategoriesCompanion.insert(
            name: trimmed,
            sortOrder: Value(maxSort + 1),
            isActive: const Value(true),
          ),
        );
  }

  Future<void> updateCategory({
    required int id,
    required String name,
    required bool isActive,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw CatalogException('Nama kategori wajib diisi.');
    }
    final dup = await (_db.select(_db.categories)
          ..where(
            (c) =>
                c.name.lower().equals(trimmed.toLowerCase()) &
                c.id.equals(id).not(),
          ))
        .getSingleOrNull();
    if (dup != null) {
      throw CatalogException('Kategori "$trimmed" sudah digunakan.');
    }
    await (_db.update(_db.categories)..where((c) => c.id.equals(id))).write(
      CategoriesCompanion(
        name: Value(trimmed),
        isActive: Value(isActive),
      ),
    );
  }

  Future<void> deleteCategory(int id) async {
    final linkedActive = await (_db.select(_db.products)
          ..where(
            (p) => p.categoryId.equals(id) & p.isActive.equals(true),
          ))
        .get();
    if (linkedActive.isNotEmpty) {
      throw CatalogException(
        'Kategori masih memiliki ${linkedActive.length} produk aktif. Pindahkan produk atau nonaktifkan kategori ini terlebih dahulu.',
      );
    }
    final linkedAny = await (_db.select(_db.products)
          ..where((p) => p.categoryId.equals(id)))
        .get();
    if (linkedAny.isNotEmpty) {
      throw CatalogException(
        'Kategori masih dirujuk oleh ${linkedAny.length} produk nonaktif. Nonaktifkan kategori alih-alih menghapus permanen.',
      );
    }
    await (_db.delete(_db.categories)..where((c) => c.id.equals(id))).go();
  }

  // --- Products ---

  Stream<List<ProductWithCategory>> watchProducts({bool onlyActive = false}) {
    final query = _db.select(_db.products).join([
      innerJoin(
        _db.categories,
        _db.categories.id.equalsExp(_db.products.categoryId),
      ),
    ]);
    if (onlyActive) {
      query.where(
        _db.products.isActive.equals(true) & _db.categories.isActive.equals(true),
      );
    }
    query.orderBy([
      OrderingTerm(expression: _db.products.isActive, mode: OrderingMode.desc),
      OrderingTerm(expression: _db.categories.sortOrder),
      OrderingTerm(expression: _db.products.name),
    ]);
    return query.watch().map((rows) {
      return rows
          .map(
            (row) => ProductWithCategory(
              product: row.readTable(_db.products),
              categoryName: row.readTable(_db.categories).name,
            ),
          )
          .toList();
    });
  }

  Future<int> createProduct({
    required int categoryId,
    required String name,
    String description = '',
    required int priceDineIn,
    required int priceOnline,
    required int stock,
    bool isActive = true,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw CatalogException('Nama menu wajib diisi.');
    if (priceDineIn < 0 || priceOnline < 0) {
      throw CatalogException('Harga tidak boleh bernilai negatif.');
    }
    if (stock < 0) {
      throw CatalogException('Stok tidak boleh bernilai negatif.');
    }
    return _db.into(_db.products).insert(
          ProductsCompanion.insert(
            categoryId: categoryId,
            name: trimmed,
            description: Value(description.trim()),
            priceDineIn: priceDineIn,
            priceOnline: priceOnline,
            stock: Value(stock),
            isActive: Value(isActive),
            updatedAt: Value(DateTime.now()),
          ),
        );
  }

  Future<void> updateProduct({
    required int id,
    required int categoryId,
    required String name,
    String description = '',
    required int priceDineIn,
    required int priceOnline,
    required int stock,
    required bool isActive,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw CatalogException('Nama menu wajib diisi.');
    if (priceDineIn < 0 || priceOnline < 0) {
      throw CatalogException('Harga tidak boleh bernilai negatif.');
    }
    if (stock < 0) {
      throw CatalogException('Stok tidak boleh bernilai negatif.');
    }
    await (_db.update(_db.products)..where((p) => p.id.equals(id))).write(
      ProductsCompanion(
        categoryId: Value(categoryId),
        name: Value(trimmed),
        description: Value(description.trim()),
        priceDineIn: Value(priceDineIn),
        priceOnline: Value(priceOnline),
        stock: Value(stock),
        isActive: Value(isActive),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> toggleProductActive(int id, bool isActive) async {
    await (_db.update(_db.products)..where((p) => p.id.equals(id))).write(
      ProductsCompanion(
        isActive: Value(isActive),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  // --- Bundles ---

  /// Watches bundles along with their components and current product stock in real time.
  Stream<List<BundleWithComponents>> watchBundles({bool onlyActive = false}) {
    final bundlesQuery = _db.select(_db.bundles);
    if (onlyActive) {
      bundlesQuery.where((b) => b.isActive.equals(true));
    }
    bundlesQuery.orderBy([
      (b) => OrderingTerm(expression: b.isActive, mode: OrderingMode.desc),
      (b) => OrderingTerm(expression: b.name),
    ]);

    final itemsQuery = _db.select(_db.bundleItems).join([
      innerJoin(
        _db.products,
        _db.products.id.equalsExp(_db.bundleItems.productId),
      ),
    ]);

    // Combine both reactive streams without external rxdart dependency.
    late StreamController<List<BundleWithComponents>> controller;
    List<Bundle>? latestBundles;
    List<TypedResult>? latestItemRows;
    StreamSubscription<List<Bundle>>? subBundles;
    StreamSubscription<List<TypedResult>>? subItems;

    void emitIfReady() {
      if (latestBundles == null || latestItemRows == null) return;
      final byBundleId = <int, List<BundleComponentView>>{};
      for (final row in latestItemRows!) {
        final item = row.readTable(_db.bundleItems);
        final prod = row.readTable(_db.products);
        byBundleId.putIfAbsent(item.bundleId, () => []).add(
              BundleComponentView(bundleItem: item, product: prod),
            );
      }
      final result = latestBundles!
          .map(
            (b) => BundleWithComponents(
              bundle: b,
              components: byBundleId[b.id] ?? const [],
            ),
          )
          .toList();
      if (!controller.isClosed) {
        controller.add(result);
      }
    }

    controller = StreamController<List<BundleWithComponents>>(
      onListen: () {
        subBundles = bundlesQuery.watch().listen(
          (bundles) {
            latestBundles = bundles;
            emitIfReady();
          },
          onError: controller.addError,
        );
        subItems = itemsQuery.watch().listen(
          (rows) {
            latestItemRows = rows;
            emitIfReady();
          },
          onError: controller.addError,
        );
      },
      onCancel: () async {
        await subBundles?.cancel();
        await subItems?.cancel();
      },
    );

    return controller.stream;
  }

  Future<int> createBundle({
    required String name,
    required int priceDineIn,
    required int priceOnline,
    required List<BundleComponentInput> components,
    bool isActive = true,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw CatalogException('Nama paket bundling wajib diisi.');
    if (components.isEmpty) {
      throw CatalogException('Paket bundling harus memiliki minimal 1 komponen menu.');
    }
    if (priceDineIn < 0 || priceOnline < 0) {
      throw CatalogException('Harga paket tidak boleh negatif.');
    }
    for (final c in components) {
      if (c.qty < 1) {
        throw CatalogException('Jumlah komponen minimal 1.');
      }
    }

    // Merge duplicate productIds cleanly.
    final merged = <int, int>{};
    for (final c in components) {
      merged[c.productId] = (merged[c.productId] ?? 0) + c.qty;
    }

    return _db.transaction(() async {
      final bundleId = await _db.into(_db.bundles).insert(
            BundlesCompanion.insert(
              name: trimmed,
              priceDineIn: priceDineIn,
              priceOnline: priceOnline,
              isActive: Value(isActive),
              updatedAt: Value(DateTime.now()),
            ),
          );
      await _db.batch((batch) {
        batch.insertAll(
          _db.bundleItems,
          merged.entries
              .map(
                (e) => BundleItemsCompanion.insert(
                  bundleId: bundleId,
                  productId: e.key,
                  qty: Value(e.value),
                ),
              )
              .toList(),
        );
      });
      return bundleId;
    });
  }

  Future<void> updateBundle({
    required int id,
    required String name,
    required int priceDineIn,
    required int priceOnline,
    required List<BundleComponentInput> components,
    required bool isActive,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw CatalogException('Nama paket bundling wajib diisi.');
    if (components.isEmpty) {
      throw CatalogException('Paket bundling harus memiliki minimal 1 komponen menu.');
    }
    if (priceDineIn < 0 || priceOnline < 0) {
      throw CatalogException('Harga paket tidak boleh negatif.');
    }
    for (final c in components) {
      if (c.qty < 1) {
        throw CatalogException('Jumlah komponen minimal 1.');
      }
    }

    final merged = <int, int>{};
    for (final c in components) {
      merged[c.productId] = (merged[c.productId] ?? 0) + c.qty;
    }

    await _db.transaction(() async {
      await (_db.update(_db.bundles)..where((b) => b.id.equals(id))).write(
        BundlesCompanion(
          name: Value(trimmed),
          priceDineIn: Value(priceDineIn),
          priceOnline: Value(priceOnline),
          isActive: Value(isActive),
          updatedAt: Value(DateTime.now()),
        ),
      );
      await (_db.delete(_db.bundleItems)..where((i) => i.bundleId.equals(id)))
          .go();
      await _db.batch((batch) {
        batch.insertAll(
          _db.bundleItems,
          merged.entries
              .map(
                (e) => BundleItemsCompanion.insert(
                  bundleId: id,
                  productId: e.key,
                  qty: Value(e.value),
                ),
              )
              .toList(),
        );
      });
    });
  }

  Future<void> toggleBundleActive(int id, bool isActive) async {
    await (_db.update(_db.bundles)..where((b) => b.id.equals(id))).write(
      BundlesCompanion(
        isActive: Value(isActive),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }
}

final catalogRepositoryProvider = Provider<CatalogRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return CatalogRepository(db);
});
