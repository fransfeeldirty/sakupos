import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/pin_hasher.dart';
import '../db/app_database.dart';

class AuthException implements Exception {
  AuthException(this.message);
  final String message;

  @override
  String toString() => message;
}

class AuthRepository {
  AuthRepository(this._db);

  final AppDatabase _db;

  /// Verifies a 6-digit PIN against all active users in local SQLite.
  Future<User?> verifyPinLogin(String pin) async {
    if (!PinHasher.isValidPinFormat(pin)) return null;
    final activeUsers = await (_db.select(_db.users)
          ..where((u) => u.isActive.equals(true)))
        .get();
    for (final user in activeUsers) {
      if (PinHasher.verifyPin(pin, user.pinSalt, user.pinHash)) {
        return user;
      }
    }
    return null;
  }

  Stream<List<User>> watchAllUsers() {
    return (_db.select(_db.users)
          ..orderBy([
            (u) => OrderingTerm(expression: u.isActive, mode: OrderingMode.desc),
            (u) => OrderingTerm(expression: u.role),
            (u) => OrderingTerm(expression: u.name),
          ]))
        .watch();
  }

  Future<User?> getUserById(int id) {
    return (_db.select(_db.users)..where((u) => u.id.equals(id)))
        .getSingleOrNull();
  }

  Future<void> _ensurePinUniqueAmongActive(String pin, {int? excludeUserId}) async {
    final activeUsers = await (_db.select(_db.users)
          ..where((u) => u.isActive.equals(true)))
        .get();
    for (final u in activeUsers) {
      if (excludeUserId != null && u.id == excludeUserId) continue;
      if (PinHasher.verifyPin(pin, u.pinSalt, u.pinHash)) {
        throw AuthException(
          'PIN 6 digit ini sudah digunakan oleh akun aktif lain (${u.name}). Gunakan PIN yang berbeda.',
        );
      }
    }
  }

  Future<int> createUser({
    required String name,
    required String role,
    required String pin,
    bool isActive = true,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw AuthException('Nama lengkap wajib diisi.');
    }
    if (role != 'staff' && role != 'admin') {
      throw AuthException('Role tidak valid.');
    }
    if (!PinHasher.isValidPinFormat(pin)) {
      throw AuthException('PIN harus terdiri dari tepat 6 digit angka.');
    }
    if (isActive) {
      await _ensurePinUniqueAmongActive(pin);
    }

    final salt = PinHasher.generateSalt();
    final hash = PinHasher.hashPin(pin, salt);

    return _db.into(_db.users).insert(
          UsersCompanion.insert(
            name: trimmedName,
            role: role,
            pinSalt: salt,
            pinHash: hash,
            isActive: Value(isActive),
          ),
        );
  }

  Future<void> updateUser({
    required int id,
    required String name,
    required String role,
    String? newPin,
    required bool isActive,
  }) async {
    final existing = await getUserById(id);
    if (existing == null) {
      throw AuthException('Akun tidak ditemukan.');
    }

    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw AuthException('Nama lengkap wajib diisi.');
    }
    if (role != 'staff' && role != 'admin') {
      throw AuthException('Role tidak valid.');
    }

    // Guard FR-CMS-06: Cannot deactivate or demote the last active admin.
    final wasActiveAdmin = existing.role == 'admin' && existing.isActive;
    final willRemainActiveAdmin = role == 'admin' && isActive;
    if (wasActiveAdmin && !willRemainActiveAdmin) {
      final activeAdmins = await (_db.select(_db.users)
            ..where(
              (u) => u.role.equals('admin') & u.isActive.equals(true),
            ))
          .get();
      if (activeAdmins.length <= 1) {
        throw AuthException(
          'Tidak dapat menonaktifkan atau mengubah role System Admin aktif terakhir.',
        );
      }
    }

    String pinSalt = existing.pinSalt;
    String pinHash = existing.pinHash;

    if (newPin != null && newPin.isNotEmpty) {
      if (!PinHasher.isValidPinFormat(newPin)) {
        throw AuthException('PIN harus terdiri dari tepat 6 digit angka.');
      }
      if (isActive) {
        await _ensurePinUniqueAmongActive(newPin, excludeUserId: id);
      }
      pinSalt = PinHasher.generateSalt();
      pinHash = PinHasher.hashPin(newPin, pinSalt);
    }

    await (_db.update(_db.users)..where((u) => u.id.equals(id))).write(
      UsersCompanion(
        name: Value(trimmedName),
        role: Value(role),
        pinSalt: Value(pinSalt),
        pinHash: Value(pinHash),
        isActive: Value(isActive),
      ),
    );
  }

  Future<void> toggleUserActive(int id, bool isActive) async {
    final existing = await getUserById(id);
    if (existing == null) {
      throw AuthException('Akun tidak ditemukan.');
    }
    await updateUser(
      id: id,
      name: existing.name,
      role: existing.role,
      isActive: isActive,
    );
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return AuthRepository(db);
});
