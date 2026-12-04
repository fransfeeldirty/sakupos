import 'package:flutter_test/flutter_test.dart';
import 'package:seporsi_mini_pos/core/utils/pin_hasher.dart';

void main() {
  group('PinHasher', () {
    test('validates exact 6-digit numeric format', () {
      expect(PinHasher.isValidPinFormat('123456'), isTrue);
      expect(PinHasher.isValidPinFormat('000000'), isTrue);
      expect(PinHasher.isValidPinFormat('12345'), isFalse);
      expect(PinHasher.isValidPinFormat('1234567'), isFalse);
      expect(PinHasher.isValidPinFormat('12345a'), isFalse);
      expect(PinHasher.isValidPinFormat(''), isFalse);
    });

    test('produces unique salts and verifies matching PIN', () {
      final saltA = PinHasher.generateSalt();
      final saltB = PinHasher.generateSalt();
      expect(saltA, isNot(equals(saltB)));
      expect(saltA.length, 32);

      final hash = PinHasher.hashPin('123456', saltA);
      expect(PinHasher.verifyPin('123456', saltA, hash), isTrue);
      expect(PinHasher.verifyPin('654321', saltA, hash), isFalse);
      expect(PinHasher.verifyPin('123456', saltB, hash), isFalse);
    });
  });
}
