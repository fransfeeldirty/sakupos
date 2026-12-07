import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/platform_file.dart';
import 'seed_data.dart';
import 'tables.dart';

part 'app_database.g.dart';

const String kDatabaseName = 'seporsi_mini_pos';
const String kDatabaseFileName = 'seporsi_mini_pos.sqlite';

Future<String> resolveDatabaseFilePath() {
  return getNativeDatabasePath(kDatabaseFileName);
}

@DriftDatabase(
  tables: [
    Users,
    Categories,
    Products,
    Bundles,
    BundleItems,
    Discounts,
    Transactions,
    TransactionItems,
    Expenses,
    AppSettings,
    CashierShifts,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? _openDefaultConnection());

  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await (update(users)
                  ..where(
                    (u) => u.name.equals('Rina') & u.role.equals('admin'),
                  ))
                .write(const UsersCompanion(name: Value('Sony Dewantara')));
          }
          if (from < 3) {
            await m.addColumn(transactions, transactions.status);
            await m.addColumn(transactions, transactions.voidedAt);
            await m.addColumn(transactions, transactions.voidedByUserId);
            await m.addColumn(transactions, transactions.voidedByName);
            await m.addColumn(transactions, transactions.voidReason);
          }
          if (from < 4) {
            await m.createTable(cashierShifts);
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON;');
          if (!kIsWeb) {
            await customStatement('PRAGMA journal_mode = WAL;');
          }
          if (details.wasCreated) {
            await seedInitialData(this);
          }
        },
      );
}

QueryExecutor _openDefaultConnection() {
  return driftDatabase(
    name: kDatabaseName,
    native: DriftNativeOptions(
      databasePath: resolveDatabaseFilePath,
    ),
    web: DriftWebOptions(
      sqlite3Wasm: Uri.parse('sqlite3.wasm'),
      driftWorker: Uri.parse('drift_worker.js'),
    ),
  );
}

/// Manages lifecycle of the single local [AppDatabase] instance so that
/// database restore can cleanly close, replace, and reopen the SQLite file.
class DatabaseController extends Notifier<AppDatabase> {
  @override
  AppDatabase build() {
    final db = AppDatabase();
    ref.onDispose(() {
      db.close();
    });
    return db;
  }

  /// Closes the current DB, runs [swapAction] to replace the `.sqlite` file,
  /// and opens a fresh [AppDatabase] instance so all providers reload cleanly.
  Future<void> replaceAndReopen(Future<void> Function() swapAction) async {
    final oldDb = state;
    await oldDb.close();
    await swapAction();
    state = AppDatabase();
  }
}

final appDatabaseProvider =
    NotifierProvider<DatabaseController, AppDatabase>(DatabaseController.new);
