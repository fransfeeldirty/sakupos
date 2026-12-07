import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:seporsi_mini_pos/core/utils/image_validator.dart';

void main() {
  group('validateUploadedImageBytes', () {
    test('accepts valid PNG, JPEG, and WebP magic bytes under 2 MB', () {
      final png = Uint8List.fromList([
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0,
      ]);
      final jpg = Uint8List.fromList([
        0xFF, 0xD8, 0xFF, 0xE0, 0, 0, 0, 0, 0, 0, 0, 0,
      ]);
      final webp = Uint8List.fromList([
        0x52, 0x49, 0x46, 0x46, 0, 0, 0, 0, 0x57, 0x45, 0x42, 0x50,
      ]);

      expect(validateUploadedImageBytes(png), isNull);
      expect(validateUploadedImageBytes(jpg), isNull);
      expect(validateUploadedImageBytes(webp), isNull);
    });

    test('rejects empty bytes, non-image bytes, and files over 2 MB', () {
      expect(validateUploadedImageBytes(Uint8List(0)), isNotNull);
      expect(
        validateUploadedImageBytes(
          Uint8List.fromList('not an image file'.codeUnits),
        ),
        isNotNull,
      );
      final oversized = Uint8List(kMaxUploadedImageBytes + 1);
      oversized.setRange(0, 4, [0x89, 0x50, 0x4E, 0x47]);
      expect(validateUploadedImageBytes(oversized), contains('2 MB'));
    });
  });
}
