import 'dart:typed_data';

/// Maximum uploaded image size (2 MB) for logos and QRIS assets.
const int kMaxUploadedImageBytes = 2 * 1024 * 1024;

/// Validates that [bytes] is a non-empty PNG, JPEG, or WebP image within [kMaxUploadedImageBytes].
/// Returns `null` when valid, or an Indonesian user-facing error message when invalid.
String? validateUploadedImageBytes(Uint8List bytes) {
  if (bytes.isEmpty) {
    return 'File gambar kosong.';
  }
  if (bytes.length > kMaxUploadedImageBytes) {
    return 'Ukuran gambar terlalu besar (maksimal 2 MB).';
  }
  if (_isPng(bytes) || _isJpeg(bytes) || _isWebp(bytes)) {
    return null;
  }
  return 'Format file tidak valid. Gunakan gambar PNG, JPG, atau WebP asli.';
}

bool _isPng(Uint8List b) =>
    b.length >= 8 &&
    b[0] == 0x89 &&
    b[1] == 0x50 &&
    b[2] == 0x4E &&
    b[3] == 0x47 &&
    b[4] == 0x0D &&
    b[5] == 0x0A &&
    b[6] == 0x1A &&
    b[7] == 0x0A;

bool _isJpeg(Uint8List b) =>
    b.length >= 3 && b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF;

bool _isWebp(Uint8List b) =>
    b.length >= 12 &&
    b[0] == 0x52 &&
    b[1] == 0x49 &&
    b[2] == 0x46 &&
    b[3] == 0x46 &&
    b[8] == 0x57 &&
    b[9] == 0x45 &&
    b[10] == 0x42 &&
    b[11] == 0x50;
