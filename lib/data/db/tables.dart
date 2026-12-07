import 'package:drift/drift.dart';

class Users extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get role => text()(); // 'staff' | 'admin'
  TextColumn get pinHash => text()();
  TextColumn get pinSalt => text()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class Categories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().unique()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
}

class Products extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get categoryId => integer().references(Categories, #id)();
  TextColumn get name => text()();
  TextColumn get description => text().withDefault(const Constant(''))();
  IntColumn get priceDineIn => integer()();
  IntColumn get priceOnline => integer()();
  IntColumn get stock => integer().withDefault(const Constant(0))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

class Bundles extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  IntColumn get priceDineIn => integer()();
  IntColumn get priceOnline => integer()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

class BundleItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get bundleId =>
      integer().references(Bundles, #id, onDelete: KeyAction.cascade)();
  IntColumn get productId => integer().references(Products, #id)();
  IntColumn get qty => integer().withDefault(const Constant(1))();
}

class Discounts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get type => text()(); // 'percent' | 'fixed'
  IntColumn get value => integer()();
  BoolColumn get allowStaff => boolean().withDefault(const Constant(true))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
}

class Transactions extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get invoiceNo => text().unique()();
  IntColumn get userId => integer().references(Users, #id)();
  TextColumn get cashierName => text()();
  TextColumn get orderType => text()(); // 'dine_in' | 'online'
  TextColumn get paymentMethod => text()(); // 'cash' | 'qris'
  IntColumn get subtotal => integer()();
  IntColumn get discountId =>
      integer().nullable().references(Discounts, #id)();
  TextColumn get discountType =>
      text().withDefault(const Constant('none'))(); // 'percent' | 'fixed' | 'none'
  IntColumn get discountValue => integer().withDefault(const Constant(0))();
  IntColumn get discountAmount => integer().withDefault(const Constant(0))();
  IntColumn get totalAmount => integer()();
  IntColumn get cashReceived => integer().withDefault(const Constant(0))();
  IntColumn get changeAmount => integer().withDefault(const Constant(0))();
  TextColumn get status =>
      text().withDefault(const Constant('completed'))(); // 'completed' | 'voided'
  DateTimeColumn get voidedAt => dateTime().nullable()();
  IntColumn get voidedByUserId =>
      integer().nullable().references(Users, #id)();
  TextColumn get voidedByName => text().nullable()();
  TextColumn get voidReason => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class TransactionItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get transactionId =>
      integer().references(Transactions, #id, onDelete: KeyAction.cascade)();
  TextColumn get itemType => text()(); // 'product' | 'bundle'
  IntColumn get refId => integer()();
  TextColumn get itemName => text()();
  IntColumn get unitPrice => integer()();
  IntColumn get qty => integer()();
  IntColumn get lineTotal => integer()();
}

class Expenses extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get userId => integer().references(Users, #id)();
  TextColumn get expenseDate => text()(); // 'YYYY-MM-DD'
  TextColumn get category => text()();
  IntColumn get amount => integer()();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

class CashierShifts extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get openedByUserId => integer().references(Users, #id)();
  TextColumn get openedByName => text()();
  DateTimeColumn get openedAt => dateTime().withDefault(currentDateAndTime)();
  IntColumn get openingCash => integer()();
  TextColumn get openingNote => text().withDefault(const Constant(''))();

  /// 'open' | 'closed'
  TextColumn get status => text().withDefault(const Constant('open'))();

  IntColumn get closedByUserId =>
      integer().nullable().references(Users, #id)();
  TextColumn get closedByName => text().nullable()();
  DateTimeColumn get closedAt => dateTime().nullable()();

  IntColumn get cashSales => integer().withDefault(const Constant(0))();
  IntColumn get qrisSales => integer().withDefault(const Constant(0))();
  IntColumn get transactionCount => integer().withDefault(const Constant(0))();
  IntColumn get voidCount => integer().withDefault(const Constant(0))();
  IntColumn get voidAmount => integer().withDefault(const Constant(0))();

  /// Snapshot: openingCash + cashSales
  IntColumn get expectedCash => integer().withDefault(const Constant(0))();
  IntColumn get actualCash => integer().nullable()();

  /// Snapshot: actualCash - expectedCash (0 = pas, >0 = lebih, <0 = kurang)
  IntColumn get cashDifference => integer().nullable()();
  TextColumn get closingNote => text().withDefault(const Constant(''))();
}
