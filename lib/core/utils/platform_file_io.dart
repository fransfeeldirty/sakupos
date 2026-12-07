import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

const bool kSupportsNativeSqliteBackup = true;

bool get _isDesktop =>
    Platform.isWindows || Platform.isMacOS || Platform.isLinux;

void updateBrowserBranding({
  required String title,
  required String logoDataUrl,
}) {}

Future<String> getNativeDatabasePath(String fileName) async {
  final dir = await getApplicationDocumentsDirectory();
  return p.join(dir.path, fileName);
}

Future<String> saveLocalImageBytes({
  required Uint8List bytes,
  required String fileName,
  required String folderName,
  required String filePrefix,
  String? previousValue,
}) async {
  final appDir = await getApplicationDocumentsDirectory();
  final mediaDir = Directory(p.join(appDir.path, folderName));
  if (!await mediaDir.exists()) {
    await mediaDir.create(recursive: true);
  }
  final ext = p.extension(fileName).toLowerCase();
  final safeExt =
      (ext == '.png' || ext == '.jpg' || ext == '.jpeg' || ext == '.webp')
          ? ext
          : '.png';
  final ts = DateTime.now().millisecondsSinceEpoch;
  final destPath = p.join(mediaDir.path, '${filePrefix}_$ts$safeExt');
  await File(destPath).writeAsBytes(bytes, flush: true);

  if (previousValue != null &&
      previousValue.isNotEmpty &&
      !previousValue.startsWith('data:') &&
      previousValue != destPath) {
    await deleteLocalImage(previousValue);
  }
  return destPath;
}

Future<void> deleteLocalImage(String savedValue) async {
  if (savedValue.isEmpty || savedValue.startsWith('data:')) return;
  try {
    final appDir = await getApplicationDocumentsDirectory();
    final canonicalRoot = p.canonicalize(appDir.path);
    final canonicalTarget = p.canonicalize(savedValue);
    if (!p.isWithin(canonicalRoot, canonicalTarget)) {
      return;
    }
    final file = File(canonicalTarget);
    if (await file.exists()) {
      await file.delete();
    }
  } catch (_) {}
}

bool hasValidLocalImage(String savedValue) {
  if (savedValue.isEmpty) return false;
  if (savedValue.startsWith('data:image/')) return true;
  return File(savedValue).existsSync();
}

Widget buildLocalImageWidget(
  String savedValue, {
  double? width,
  double? height,
  BoxFit fit = BoxFit.contain,
  String? fallbackAsset,
}) {
  if (savedValue.startsWith('data:image/')) {
    final comma = savedValue.indexOf(',');
    if (comma > 0) {
      final bytes = base64Decode(savedValue.substring(comma + 1));
      return Image.memory(bytes, width: width, height: height, fit: fit);
    }
  }
  if (savedValue.isNotEmpty && File(savedValue).existsSync()) {
    return Image.file(
      File(savedValue),
      width: width,
      height: height,
      fit: fit,
    );
  }
  if (fallbackAsset != null) {
    return Image.asset(
      fallbackAsset,
      width: width,
      height: height,
      fit: fit,
    );
  }
  return const SizedBox.shrink();
}

// Backwards-compatible aliases for QRIS helpers
Future<String> saveQrisBytesLocally({
  required Uint8List bytes,
  required String fileName,
  String? previousValue,
}) =>
    saveLocalImageBytes(
      bytes: bytes,
      fileName: fileName,
      folderName: 'qris',
      filePrefix: 'merchant_qris',
      previousValue: previousValue,
    );

Future<void> deleteSavedQrisLocally(String savedValue) =>
    deleteLocalImage(savedValue);

bool hasValidQrisImage(String savedValue) => hasValidLocalImage(savedValue);

Widget buildQrisImageWidget(
  String savedValue, {
  required double width,
  required double height,
}) =>
    buildLocalImageWidget(
      savedValue,
      width: width,
      height: height,
      fallbackAsset: 'assets/images/qris_placeholder.png',
    );

Future<String> saveAndShareCsv({
  required String fileName,
  required String csvContent,
  required String subject,
}) async {
  if (_isDesktop) {
    try {
      final savedUri = await FilePicker.saveFile(
        fileName: fileName,
        bytes: Uint8List.fromList(utf8.encode(csvContent)),
        mimeType: 'text/csv',
        dialogTitle: subject,
      );
      if (savedUri != null) {
        return savedUri.isScheme('file')
            ? savedUri.toFilePath()
            : savedUri.toString();
      }
    } catch (_) {
      // Fallback to Documents/exports folder below
    }
  }

  final appDir = await getApplicationDocumentsDirectory();
  final exportDir = Directory(p.join(appDir.path, 'exports'));
  if (!await exportDir.exists()) {
    await exportDir.create(recursive: true);
  }
  final file = File(p.join(exportDir.path, fileName));
  await file.writeAsString(csvContent, encoding: utf8);
  if (!_isDesktop) {
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          subject: subject,
        ),
      );
    } catch (_) {}
  }
  return file.path;
}

Future<String> saveAndSharePng({
  required String fileName,
  required Uint8List pngBytes,
  required String subject,
}) async {
  if (_isDesktop) {
    try {
      final savedUri = await FilePicker.saveFile(
        fileName: fileName,
        bytes: pngBytes,
        mimeType: 'image/png',
        dialogTitle: subject,
      );
      if (savedUri != null) {
        return savedUri.isScheme('file')
            ? savedUri.toFilePath()
            : savedUri.toString();
      }
    } catch (_) {
      // Fallback to Documents/exports folder below
    }
  }

  final appDir = await getApplicationDocumentsDirectory();
  final exportDir = Directory(p.join(appDir.path, 'exports'));
  if (!await exportDir.exists()) {
    await exportDir.create(recursive: true);
  }
  final file = File(p.join(exportDir.path, fileName));
  await file.writeAsBytes(pngBytes, flush: true);
  if (!_isDesktop) {
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          subject: subject,
        ),
      );
    } catch (_) {}
  }
  return file.path;
}

Future<String> prepareBackupFilePath(String fileName) async {
  final appDir = await getApplicationDocumentsDirectory();
  final backupDir = Directory(p.join(appDir.path, 'backups'));
  if (!await backupDir.exists()) {
    await backupDir.create(recursive: true);
  }
  final path = p.join(backupDir.path, fileName);
  final existing = File(path);
  if (await existing.exists()) {
    await existing.delete();
  }
  return path;
}

Future<bool> fileExistsAtPath(String path) => File(path).exists();

Future<void> shareBackupFile(String path, String subject) async {
  if (_isDesktop) {
    try {
      final bytes = await File(path).readAsBytes();
      await FilePicker.saveFile(
        fileName: p.basename(path),
        bytes: bytes,
        mimeType: 'application/x-sqlite3',
        dialogTitle: subject,
      );
    } catch (_) {}
    return;
  }
  try {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(path)],
        subject: subject,
      ),
    );
  } catch (_) {}
}

Future<Uint8List> readFileBytesFromPath(String path) =>
    File(path).readAsBytes();

Future<void> replaceNativeSqliteFile({
  required String targetPath,
  required Uint8List restoredBytes,
}) async {
  for (final suffix in ['-wal', '-shm']) {
    final sidecar = File('$targetPath$suffix');
    if (await sidecar.exists()) {
      await sidecar.delete();
    }
  }
  final target = File(targetPath);
  if (!await target.parent.exists()) {
    await target.parent.create(recursive: true);
  }
  await target.writeAsBytes(restoredBytes, flush: true);
}
