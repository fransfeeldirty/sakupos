import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seporsi_mini_pos/data/db/app_database.dart';
import 'package:seporsi_mini_pos/data/repositories/backup_repository.dart';

class _TestDbController extends DatabaseController {
  _TestDbController(this._db);
  final AppDatabase _db;

  @override
  AppDatabase build() => _db;
}

void main() {
  group('BrandSettings bill template fields', () {
    test('provides safe defaults when map is empty', () {
      final brand = BrandSettings.fromMap(const {});
      expect(brand.storeAddress, '');
      expect(brand.storePhone, '');
      expect(brand.receiptFooter, kDefaultReceiptFooter);
      expect(brand.billShowLogo, isTrue);
      expect(brand.billPaperWidth, '58mm');
      expect(brand.billAutoPreview, isFalse);
    });

    test('falls back to 58mm when bill_paper_width is invalid', () {
      final brand = BrandSettings.fromMap(const {
        'bill_paper_width': '999mm',
        'bill_show_logo': 'false',
        'bill_auto_preview': 'true',
      });
      expect(brand.billPaperWidth, '58mm');
      expect(brand.billShowLogo, isFalse);
      expect(brand.billAutoPreview, isTrue);
    });

    test('persists bill template settings and validates logo bytes', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWith(() => _TestDbController(db)),
        ],
      );
      addTearDown(container.dispose);

      final repo = container.read(backupRepositoryProvider);

      await repo.saveBillTemplateSettings(
        storeAddress: '  Jl. Kopi No. 12, Jakarta  ',
        storePhone: ' 0812-3456-7890 ',
        receiptFooter: '  Terima kasih sudah mampir!  ',
        billShowLogo: false,
        billPaperWidth: '80mm',
        billAutoPreview: true,
      );

      final loaded = await repo.getBrandSettings();
      expect(loaded.storeAddress, 'Jl. Kopi No. 12, Jakarta');
      expect(loaded.storePhone, '0812-3456-7890');
      expect(loaded.receiptFooter, 'Terima kasih sudah mampir!');
      expect(loaded.billShowLogo, isFalse);
      expect(loaded.billPaperWidth, '80mm');
      expect(loaded.billAutoPreview, isTrue);

      await expectLater(
        () => repo.saveBrandLogoBytes(
          bytes: Uint8List.fromList('fake png'.codeUnits),
          fileName: 'logo.png',
        ),
        throwsA(isA<BackupException>()),
      );
    });
  });
}
