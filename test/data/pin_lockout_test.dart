import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seporsi_mini_pos/data/db/app_database.dart';
import 'package:seporsi_mini_pos/data/repositories/auth_repository.dart';

import '../test_helpers.dart';

void main() {
  group('Persistent PIN & Void Admin PIN Brute-Force Lockout', () {
    test('locks out after 5 failed Void Admin PIN attempts and persists in DB', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await seedTestFixtures(db);

      final repo = AuthRepository(db);
      final baseTime = DateTime(2026, 12, 7, 10, 0, 0);

      // 4 wrong attempts (including staff PIN 654321 when requireAdmin: true)
      for (var i = 0; i < 4; i++) {
        final res = await repo.verifyPinWithLockout(
          i == 0 ? '654321' : '00000$i',
          requireAdmin: true,
          now: baseTime,
        );
        expect(res.user, isNull);
        expect(res.lockout.isLockedAt(baseTime), isFalse);
        expect(res.lockout.failedAttempts, i + 1);
      }

      // 5th wrong attempt triggers 30s lockout
      final fifth = await repo.verifyPinWithLockout(
        '999999',
        requireAdmin: true,
        now: baseTime,
      );
      expect(fifth.user, isNull);
      expect(fifth.lockout.isLockedAt(baseTime), isTrue);
      expect(fifth.lockout.remainingSecondsAt(baseTime), 30);

      // Even a brand new AuthRepository instance (simulating app restart) sees lockout
      final restartedRepo = AuthRepository(db);
      final duringLockout = await restartedRepo.verifyPinWithLockout(
        '123456', // valid Admin PIN must still be rejected while locked
        requireAdmin: true,
        now: baseTime.add(const Duration(seconds: 10)),
      );
      expect(duringLockout.user, isNull);
      expect(duringLockout.lockout.isLockedAt(baseTime.add(const Duration(seconds: 10))), isTrue);
      expect(duringLockout.lockout.remainingSecondsAt(baseTime.add(const Duration(seconds: 10))), 20);

      // After 31 seconds, lockout expires and valid Admin PIN succeeds and resets counter
      final afterLockout = await restartedRepo.verifyPinWithLockout(
        '123456',
        requireAdmin: true,
        now: baseTime.add(const Duration(seconds: 31)),
      );
      expect(afterLockout.user, isNotNull);
      expect(afterLockout.user!.role, 'admin');
      expect(afterLockout.lockout.failedAttempts, 0);
      expect(afterLockout.lockout.isLockedAt(baseTime.add(const Duration(seconds: 31))), isFalse);
    });
  });
}
