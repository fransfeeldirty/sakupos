import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

/// Public distribution repository holding ONLY release `.apk` and `version.json`
/// (main source code repository remains 100% Private).
const String kReleaseRepository = 'harismuda/seporsi-pos-releases';
const String kReleaseManifestUrl =
    'https://github.com/$kReleaseRepository/releases/latest/download/version.json';
const String kGithubLatestReleaseUrl =
    'https://api.github.com/repos/$kReleaseRepository/releases/latest';
const String kFallbackAppVersion = '1.0.0';

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.currentVersion,
    required this.latestVersion,
    required this.tagName,
    required this.releaseNotes,
    required this.downloadUrl,
    required this.releasePageUrl,
    this.publishedAt,
  });

  final String currentVersion;
  final String latestVersion;
  final String tagName;
  final String releaseNotes;
  final String downloadUrl;
  final String releasePageUrl;
  final DateTime? publishedAt;
}

/// Normalizes version strings like `v1.2.3+10` or `1.2.3` into `[1, 2, 3]`.
List<int> parseSemver(String raw) {
  var cleaned = raw.trim();
  if (cleaned.startsWith('v') || cleaned.startsWith('V')) {
    cleaned = cleaned.substring(1);
  }
  final plusIdx = cleaned.indexOf('+');
  if (plusIdx >= 0) {
    cleaned = cleaned.substring(0, plusIdx);
  }
  final dashIdx = cleaned.indexOf('-');
  if (dashIdx >= 0) {
    cleaned = cleaned.substring(0, dashIdx);
  }
  final parts = cleaned.split('.');
  return List<int>.generate(3, (i) {
    if (i >= parts.length) return 0;
    return int.tryParse(parts[i]) ?? 0;
  });
}

/// Returns `true` when [latest] is strictly greater than [current] using semver.
bool isNewerVersion(String current, String latest) {
  final cur = parseSemver(current);
  final lat = parseSemver(latest);
  for (var i = 0; i < 3; i++) {
    if (lat[i] > cur[i]) return true;
    if (lat[i] < cur[i]) return false;
  }
  return false;
}

String normalizeVersionLabel(String raw) {
  final parts = parseSemver(raw);
  return '${parts[0]}.${parts[1]}.${parts[2]}';
}

Future<String> getCurrentAppVersion() async {
  try {
    final info = await PackageInfo.fromPlatform();
    if (info.version.trim().isNotEmpty) {
      return normalizeVersionLabel(info.version);
    }
  } catch (_) {}
  return kFallbackAppVersion;
}

bool _isWindowsPlatform(TargetPlatform? platformOverride) {
  if (kIsWeb) return false;
  return (platformOverride ?? defaultTargetPlatform) == TargetPlatform.windows;
}

AppUpdateInfo? _parseManifestJson(
  Map<String, dynamic> data,
  String currentVersion, {
  TargetPlatform? platformOverride,
}) {
  final tagName = (data['tag'] as String?)?.trim() ??
      (data['version'] as String?)?.trim() ??
      '';
  if (tagName.isEmpty || !isNewerVersion(currentVersion, tagName)) {
    return null;
  }

  final releasePageUrl = (data['release_url'] as String?)?.trim() ??
      'https://github.com/$kReleaseRepository/releases/latest';
  final apkUrl = (data['apk_url'] as String?)?.trim() ?? '';
  final windowsUrl = (data['windows_url'] as String?)?.trim() ?? '';
  final preferredUrl = _isWindowsPlatform(platformOverride)
      ? (windowsUrl.isNotEmpty ? windowsUrl : releasePageUrl)
      : (apkUrl.isNotEmpty ? apkUrl : releasePageUrl);
  final releaseNotes = (data['notes'] as String?)?.trim() ?? '';
  final publishedRaw = data['published_at'] as String?;

  return AppUpdateInfo(
    currentVersion: currentVersion,
    latestVersion: normalizeVersionLabel(tagName),
    tagName: tagName.startsWith('v') ? tagName : 'v$tagName',
    releaseNotes: releaseNotes,
    downloadUrl: preferredUrl,
    releasePageUrl: releasePageUrl,
    publishedAt: publishedRaw != null ? DateTime.tryParse(publishedRaw) : null,
  );
}

AppUpdateInfo? _parseGithubReleaseApiJson(
  Map<String, dynamic> data,
  String currentVersion, {
  TargetPlatform? platformOverride,
}) {
  final tagName = (data['tag_name'] as String?)?.trim() ?? '';
  if (tagName.isEmpty || !isNewerVersion(currentVersion, tagName)) {
    return null;
  }

  final releasePageUrl = (data['html_url'] as String?)?.trim() ??
      'https://github.com/$kReleaseRepository/releases/latest';
  final releaseNotes = (data['body'] as String?)?.trim() ?? '';
  final publishedRaw = data['published_at'] as String?;
  final isWindows = _isWindowsPlatform(platformOverride);

  var downloadUrl = releasePageUrl;
  final assets = data['assets'];
  if (assets is List) {
    for (final asset in assets) {
      if (asset is Map<String, dynamic>) {
        final name = (asset['name'] as String?)?.toLowerCase() ?? '';
        final url = (asset['browser_download_url'] as String?)?.trim() ?? '';
        if (url.isEmpty) continue;
        if (isWindows &&
            (name.endsWith('-windows-x64.zip') ||
                name.endsWith('.zip') ||
                name.endsWith('.exe'))) {
          downloadUrl = url;
          break;
        }
        if (!isWindows && name.endsWith('.apk')) {
          downloadUrl = url;
          break;
        }
      }
    }
  }

  return AppUpdateInfo(
    currentVersion: currentVersion,
    latestVersion: normalizeVersionLabel(tagName),
    tagName: tagName,
    releaseNotes: releaseNotes,
    downloadUrl: downloadUrl,
    releasePageUrl: releasePageUrl,
    publishedAt: publishedRaw != null ? DateTime.tryParse(publishedRaw) : null,
  );
}

/// Checks `harismuda/seporsi-pos-releases` for a newer version.
/// - On native Android/Windows: fetches static `version.json` asset first (zero API rate limit!),
///   falling back to GitHub Releases API if unavailable.
/// - On Web: uses CORS-enabled GitHub Releases API directly.
/// - 100% offline-safe: silently returns `null` on network errors, timeouts, or non-200 responses.
Future<AppUpdateInfo?> checkLatestGithubRelease({
  http.Client? client,
  String? currentVersionOverride,
  bool? preferManifestOverride,
  TargetPlatform? platformOverride,
}) async {
  final ownClient = client == null;
  final httpClient = client ?? http.Client();
  final preferManifest = preferManifestOverride ?? !kIsWeb;

  try {
    final currentVersion = normalizeVersionLabel(
      currentVersionOverride ?? await getCurrentAppVersion(),
    );

    // 1. Primary on native: direct `version.json` from release CDN (no 60 req/hr API rate limit)
    if (preferManifest) {
      try {
        final manifestResp = await httpClient
            .get(
              Uri.parse(kReleaseManifestUrl),
              headers: const {'User-Agent': 'Seporsi-Mini-POS'},
            )
            .timeout(const Duration(seconds: 5));

        if (manifestResp.statusCode == 200) {
          final decoded = jsonDecode(manifestResp.body);
          if (decoded is Map<String, dynamic>) {
            return _parseManifestJson(
              decoded,
              currentVersion,
              platformOverride: platformOverride,
            );
          }
        }
      } catch (_) {
        // Fall through to GitHub Releases API
      }
    }

    // 2. Fallback / Web primary: GitHub Releases API (CORS enabled)
    final apiResp = await httpClient
        .get(
          Uri.parse(kGithubLatestReleaseUrl),
          headers: const {
            'Accept': 'application/vnd.github+json',
            'User-Agent': 'Seporsi-Mini-POS',
          },
        )
        .timeout(const Duration(seconds: 5));

    if (apiResp.statusCode != 200) return null;

    final decoded = jsonDecode(apiResp.body);
    if (decoded is! Map<String, dynamic>) return null;

    return _parseGithubReleaseApiJson(
      decoded,
      currentVersion,
      platformOverride: platformOverride,
    );
  } catch (_) {
    // Offline / Airplane mode / timeout -> silently ignore so POS stays unaffected
    return null;
  } finally {
    if (ownClient) {
      httpClient.close();
    }
  }
}

class UpdateCheckState {
  const UpdateCheckState({
    this.currentVersion = kFallbackAppVersion,
    this.availableUpdate,
    this.isChecking = false,
    this.dismissed = false,
  });

  final String currentVersion;
  final AppUpdateInfo? availableUpdate;
  final bool isChecking;
  final bool dismissed;

  bool get shouldShowBanner => availableUpdate != null && !dismissed;

  UpdateCheckState copyWith({
    String? currentVersion,
    AppUpdateInfo? availableUpdate,
    bool clearUpdate = false,
    bool? isChecking,
    bool? dismissed,
  }) {
    return UpdateCheckState(
      currentVersion: currentVersion ?? this.currentVersion,
      availableUpdate:
          clearUpdate ? null : (availableUpdate ?? this.availableUpdate),
      isChecking: isChecking ?? this.isChecking,
      dismissed: dismissed ?? this.dismissed,
    );
  }
}

class UpdateController extends Notifier<UpdateCheckState> {
  bool _hasTriggeredInitialCheck = false;

  @override
  UpdateCheckState build() {
    Future.microtask(_initVersionAndCheck);
    return const UpdateCheckState();
  }

  Future<void> _initVersionAndCheck() async {
    if (_hasTriggeredInitialCheck) return;
    _hasTriggeredInitialCheck = true;
    final version = await getCurrentAppVersion();
    if (!ref.mounted) return;
    state = state.copyWith(currentVersion: version);
    await checkForUpdates();
  }

  Future<AppUpdateInfo?> checkForUpdates({bool resetDismiss = false}) async {
    if (state.isChecking) return state.availableUpdate;
    state = state.copyWith(
      isChecking: true,
      dismissed: resetDismiss ? false : state.dismissed,
    );
    final version = await getCurrentAppVersion();
    final info = await checkLatestGithubRelease(currentVersionOverride: version);
    if (!ref.mounted) return null;
    state = state.copyWith(
      currentVersion: version,
      availableUpdate: info,
      clearUpdate: info == null,
      isChecking: false,
      dismissed: resetDismiss ? false : state.dismissed,
    );
    return info;
  }

  void dismissBanner() {
    state = state.copyWith(dismissed: true);
  }
}

final updateControllerProvider =
    NotifierProvider<UpdateController, UpdateCheckState>(UpdateController.new);
