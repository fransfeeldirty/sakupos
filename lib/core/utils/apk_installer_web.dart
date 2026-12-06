bool get supportsInAppApkInstall => false;
bool get supportsHomeShortcut => false;

class DownloadCancelledException implements Exception {
  const DownloadCancelledException();
}

class ApkDownloadToken {
  bool _cancelled = false;
  bool get isCancelled => _cancelled;
  void cancel() => _cancelled = true;
}

enum ApkInstallResult {
  started,
  permissionRequired,
}

Future<String> downloadApkFile({
  required String url,
  required String tagName,
  required void Function(int receivedBytes, int totalBytes) onProgress,
  required ApkDownloadToken cancelToken,
}) async {
  throw UnsupportedError('In-app APK download hanya tersedia di Android.');
}

Future<ApkInstallResult> triggerNativeApkInstall(String filePath) async {
  throw UnsupportedError('Instalasi APK langsung hanya tersedia di Android.');
}

Future<bool> pinBrandHomeShortcut({
  required String label,
  String? iconPath,
}) async {
  return false;
}
