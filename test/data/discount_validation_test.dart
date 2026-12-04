import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seporsi_mini_pos/data/db/app_database.dart';
import 'package:seporsi_mini_pos/data/repositories/discount_repository.dart';

import '../test_helpers.dart';

void main() {
  group('DiscountCalculator (FR-POS-06)', () {
    test('uses integer floor division for percent discounts', () {
      // 15500 * 10 ~/ 100 = 1550
      expect(
        DiscountCalculator.calculateAmount(
          subtotal: 15500,
          type: 'percent',
          value: 10,
        ),
        1550,
      );
      // 12345 * 7 ~/ 100 = 864 (floor, never double)
      expect(
        DiscountCalculator.calculateAmount(
          subtotal: 12345,
          type: 'percent',
          value: 7,
        ),
        864,
      );
      expect(
        DiscountCalculator.calculateTotal(
          subtotal: 12345,
          type: 'percent',
          value: 7,
        ),
        11481,
      );
    });

    test('validates percent bounds 0..100', () {
      expect(
        DiscountCalculator.validate(subtotal: 20000, type: 'percent', value: 0),
        isNull,
      );
      expect(
        DiscountCalculator.validate(
          subtotal: 20000,
          type: 'percent',
          value: 100,
        ),
        isNull,
      );
      expect(
        DiscountCalculator.validate(
          subtotal: 20000,
          type: 'percent',
          value: 101,
        ),
        isNotNull,
      );
      expect(
        DiscountCalculator.validate(
          subtotal: 20000,
          type: 'percent',
          value: -5,
        ),
        isNotNull,
      );
    });

    test('rejects fixed Rupiah discount exceeding subtotal', () {
      expect(
        DiscountCalculator.validate(
          subtotal: 15000,
          type: 'fixed',
          value: 15000,
        ),
        isNull,
      );
      expect(
        DiscountCalculator.validate(
          subtotal: 15000,
          type: 'fixed',
          value: 15001,
        ),
        '> Subtotal',
      );
    });
  });

  group('DiscountRepository role access filter', () {
    late AppDatabase db;
    late DiscountRepository repo;

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      repo = DiscountRepository(db);
      await seedTestFixtures(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('Staff only receives discounts with allow_staff = true', () async {
      final staffDiscounts = await repo.watchActiveDiscountsForRole('staff').first;
      final adminDiscounts = await repo.watchActiveDiscountsForRole('admin').first;

      expect(staffDiscounts.length, 2); // Promo Pagi, Diskon Member
      expect(
        staffDiscounts.every((d) => d.allowStaff),
        isTrue,
      );
      expect(adminDiscounts.length, 3); // Includes Diskon Karyawan (20%)
    });
  });
}
