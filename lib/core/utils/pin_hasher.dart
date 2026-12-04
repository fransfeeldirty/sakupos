import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Secure offline PIN hashing utility using SHA-256 + random salt.
abstract final class PinHasher {
  static final RegExp _sixDigitRegex = RegExp(r'^\d{6}$');

  static bool isValidPinFormat(String pin) => _sixDigitRegex.hasMatch(pin);

  /// Generates a 16-byte cryptographically secure random hex salt.
  static String generateSalt() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  /// Computes SHA-256 hash of `salt:pin` (UTF-8 encoded).
  static String hashPin(String pin, String salt) {
    final input = utf8.encode('$salt:$pin');
    return sha256.convert(input).toString();
  }

  /// Verifies [pin] against [expectedHash] using [salt] with constant-time compare.
  static bool verifyPin(String pin, String salt, String expectedHash) {
    if (!isValidPinFormat(pin)) return false;
    final actual = hashPin(pin, salt);
    if (actual.length != expectedHash.length) return false;
    var diff = 0;
    for (var i = 0; i < actual.length; i++) {
      diff |= actual.codeUnitAt(i) ^ expectedHash.codeUnitAt(i);
    }
    return diff == 0;
  }
}
