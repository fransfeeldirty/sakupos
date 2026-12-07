import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:share_plus/share_plus.dart';
import 'package:web/web.dart' as web;

const bool kSupportsNativeSqliteBackup = false;

String _lastBrowserTitle = '';
String _lastBrowserLogo = '';

void updateBrowserBranding({
  required String title,
  required String logoDataUrl,
}) {
  if (_lastBrowserTitle == title && _lastBrowserLogo == logoDataUrl) return;
  _lastBrowserTitle = title;
  _lastBrowserLogo = logoDataUrl;
  try {
    web.document.title = title;
    final href =
        logoDataUrl.startsWith('data:image/') ? logoDataUrl : 'favicon.png';
    final existing = web.document.querySelectorAll("link[rel*='icon']");
    for (var i = 0; i < existing.length; i++) {
      final node = existing.item(i);
      if (node.isA<web.HTMLLinkElement>()) {
        (node as web.HTMLLinkElement).href = href;
      }
    }
    if (existing.length == 0) {
      final link = web.document.createElement('link') as web.HTMLLinkElement;
      link.rel = 'icon';
      link.href = href;
      web.document.head?.append(link);
    }
  } catch (_) {}
}

Future<String> getNativeDatabasePath(String fileName) async => fileName;

Future<String> saveLocalImageBytes({
  required Uint8List bytes,
  required String fileName,
  required String folderName,
  required String filePrefix,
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

Future<void> deleteLocalImage(String savedValue) async {}

bool hasValidLocalImage(String savedValue) {
  return savedValue.startsWith('data:image/');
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

Future<String> saveAndSharePng({
  required String fileName,
  required Uint8List pngBytes,
  required String subject,
}) async {
  try {
    final blob = web.Blob(
      <JSAny>[pngBytes.toJS].toJS,
      web.BlobPropertyBag(type: 'image/png'),
    );
    final url = web.URL.createObjectURL(blob);
    final anchor = web.document.createElement('a') as web.HTMLAnchorElement;
    anchor.href = url;
    anchor.download = fileName;
    anchor.style.display = 'none';
    web.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
    web.URL.revokeObjectURL(url);
    return fileName;
  } catch (_) {
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(pngBytes, mimeType: 'image/png', name: fileName),
        ],
        subject: subject,
      ),
    );
    return fileName;
  }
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
