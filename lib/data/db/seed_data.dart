import 'package:drift/drift.dart';

import '../../core/utils/pin_hasher.dart';
import 'app_database.dart';

/// Seeds a clean initial database containing ONLY the default Superadmin account
/// and baseline app settings (zero dummy products, categories, bundles, or discounts).
Future<void> seedInitialData(AppDatabase db) async {
  final existingUsers = await db.select(db.users).get();
  if (existingUsers.isNotEmpty) return;

  await db.transaction(() async {
    // 1. Default Superadmin (1 user only)
    final adminSalt = PinHasher.generateSalt();
    await db.into(db.users).insert(
          UsersCompanion.insert(
            name: 'Sony Dewantara',
            role: 'admin',
            pinSalt: adminSalt,
            pinHash: PinHasher.hashPin('123456', adminSalt),
            isActive: const Value(true),
          ),
        );

    // 2. Default App Settings
    await db.batch((batch) {
      batch.insertAll(
        db.appSettings,
        [
          AppSettingsCompanion.insert(key: 'store_name', value: 'Kafe Seporsi'),
          AppSettingsCompanion.insert(
            key: 'store_tagline',
            value: 'Mini POS & CMS',
          ),
          AppSettingsCompanion.insert(key: 'store_logo_path', value: ''),
          AppSettingsCompanion.insert(key: 'qris_nmid', value: ''),
          AppSettingsCompanion.insert(key: 'qris_image_path', value: ''),
          AppSettingsCompanion.insert(key: 'invoice_prefix', value: 'INV'),
        ],
        mode: InsertMode.insertOrIgnore,
      );
    });
  });
}
