import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:share_plus/share_plus.dart';

const bool kSupportsNativeSqliteBackup = false;

Future<String> getNativeDatabasePath(String fileName) async => fileName;

Future<String> saveQrisBytesLocally({
  required Uint8List bytes,
  required String fileName,
  String? previousValue,
}) async {
  final lower = fileName.toLowerCase();
  final mime = lower.endsWith('.jpg') || lower.endsWith('.jpeg')
      ? 'image/jpeg'
      : lower.endsWith('.webp')
          ? 'image/webp'
          : 'image/png';
  return 'data:$mime;base64,${base64Encode(bytes)}';
}

Future<void> deleteSavedQrisLocally(String savedValue) async {}

bool hasValidQrisImage(String savedValue) {
  return savedValue.startsWith('data:image/');
}

Widget buildQrisImageWidget(
  String savedValue, {
  required double width,
  required double height,
}) {
  if (savedValue.startsWith('data:image/')) {
    final comma = savedValue.indexOf(',');
    if (comma > 0) {
      final bytes = base64Decode(savedValue.substring(comma + 1));
      return Image.memory(
        bytes,
        width: width,
        height: height,
        fit: BoxFit.contain,
      );
    }
  }
  return Image.asset(
    'assets/images/qris_placeholder.png',
    width: width,
    height: height,
    fit: BoxFit.contain,
  );
}

Future<String> saveAndShareCsv({
  required String fileName,
  required String csvContent,
  required String subject,
}) async {
  final bytes = Uint8List.fromList(utf8.encode(csvContent));
  await SharePlus.instance.share(
    ShareParams(
      files: [
        XFile.fromData(bytes, mimeType: 'text/csv', name: fileName),
      ],
      subject: subject,
    ),
  );
  return fileName;
}

Future<String> prepareBackupFilePath(String fileName) async {
  throw UnsupportedError(
    'Backup file .sqlite hanya tersedia pada aplikasi tablet/desktop (Android & Windows).',
  );
}

Future<bool> fileExistsAtPath(String path) async => false;

Future<void> shareBackupFile(String path, String subject) async {}

Future<Uint8List> readFileBytesFromPath(String path) async {
  throw UnsupportedError('Restore file .sqlite tidak didukung pada mode Web.');
}

Future<void> replaceNativeSqliteFile({
  required String targetPath,
  required Uint8List restoredBytes,
}) async {
  throw UnsupportedError('Restore file .sqlite tidak didukung pada mode Web.');
}
