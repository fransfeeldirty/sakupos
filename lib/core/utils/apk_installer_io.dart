import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

const MethodChannel _updaterChannel =
    MethodChannel('com.seporsi.seporsi_mini_pos/updater');

bool get supportsInAppApkInstall => Platform.isAndroid;
bool get supportsHomeShortcut => Platform.isAndroid;

class DownloadCancelledException implements Exception {
  const DownloadCancelledException();
}

class ApkDownloadToken {
  bool _cancelled = false;
  http.Client? _client;

  bool get isCancelled => _cancelled;

  void attach(http.Client client) {
    _client = client;
  }

  void cancel() {
    _cancelled = true;
    _client?.close();
  }
}

enum ApkInstallResult {
  started,
  permissionRequired,
}

/// Streams an APK directly into Android's `cache/updates/` directory with live progress.
Future<String> downloadApkFile({
  required String url,
  required String tagName,
  required void Function(int receivedBytes, int totalBytes) onProgress,
  required ApkDownloadToken cancelToken,
}) async {
  final tempDir = await getTemporaryDirectory();
  final updatesDir = Directory(p.join(tempDir.path, 'updates'));
  if (!await updatesDir.exists()) {
    await updatesDir.create(recursive: true);
  }

  // Clean up any stale APK files from older updates to save tablet storage
  try {
    await for (final entity in updatesDir.list()) {
      if (entity is File && entity.path.endsWith('.apk')) {
        await entity.delete();
      }
    }
  } catch (_) {}

  final safeTag = tagName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '');
  final filePath = p.join(updatesDir.path, 'seporsi-mini-pos-$safeTag.apk');
  final targetFile = File(filePath);

  final client = http.Client();
  cancelToken.attach(client);
  IOSink? sink;

  try {
    final request = http.Request('GET', Uri.parse(url));
    request.headers['User-Agent'] = 'Seporsi-Mini-POS';

    final response = await client.send(request).timeout(
          const Duration(seconds: 20),
        );
    if (response.statusCode != 200) {
      throw Exception(
        'Gagal mengunduh APK (HTTP ${response.statusCode}).',
      );
    }

    final totalBytes = response.contentLength ?? -1;
    var receivedBytes = 0;
    sink = targetFile.openWrite();

    await for (final chunk in response.stream) {
      if (cancelToken.isCancelled) {
        throw const DownloadCancelledException();
      }
      sink.add(chunk);
      receivedBytes += chunk.length;
      onProgress(receivedBytes, totalBytes);
    }

    await sink.flush();
    await sink.close();
    sink = null;

    if (receivedBytes <= 0) {
      throw Exception('File APK yang diunduh kosong.');
    }

    return filePath;
  } catch (e) {
    try {
      await sink?.close();
    } catch (_) {}
    try {
      if (await targetFile.exists()) {
        await targetFile.delete();
      }
    } catch (_) {}
    if (cancelToken.isCancelled) {
      throw const DownloadCancelledException();
    }
    rethrow;
  } finally {
    client.close();
  }
}

/// Triggers the native Android system APK installer via FileProvider.
Future<ApkInstallResult> triggerNativeApkInstall(String filePath) async {
  final res = await _updaterChannel.invokeMethod<String>(
    'installApk',
    {'filePath': filePath},
  );
  if (res == 'permission_required') {
    return ApkInstallResult.permissionRequired;
  }
  return ApkInstallResult.started;
}

/// Requests Android launcher to pin a Home Screen shortcut with the user's
/// custom brand name and uploaded logo (Android 8.0+ / API 26+).
Future<bool> pinBrandHomeShortcut({
  required String label,
  String? iconPath,
}) async {
  if (!Platform.isAndroid) return false;
  final res = await _updaterChannel.invokeMethod<String>(
    'pinHomeShortcut',
    {
      'label': label,
      'iconPath': iconPath ?? '',
    },
  );
  return res == 'requested';
}
