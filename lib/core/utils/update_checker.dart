import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

const String kGithubRepository = 'harismuda/project-pos-mobile';
const String kGithubLatestReleaseUrl =
    'https://api.github.com/repos/$kGithubRepository/releases/latest';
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

/// Checks GitHub Releases for a newer version.
/// 100% offline-safe: silently returns `null` on network errors, timeouts, or non-200 responses.
Future<AppUpdateInfo?> checkLatestGithubRelease({
  http.Client? client,
  String? currentVersionOverride,
}) async {
  final ownClient = client == null;
  final httpClient = client ?? http.Client();
  try {
    final currentVersion = normalizeVersionLabel(
      currentVersionOverride ?? await getCurrentAppVersion(),
    );

    final response = await httpClient
        .get(
          Uri.parse(kGithubLatestReleaseUrl),
          headers: const {
            'Accept': 'application/vnd.github+json',
            'User-Agent': 'Seporsi-Mini-POS',
          },
        )
        .timeout(const Duration(seconds: 5));

    if (response.statusCode != 200) return null;

    final data = jsonDecode(response.body);
    if (data is! Map<String, dynamic>) return null;

    final tagName = (data['tag_name'] as String?)?.trim() ?? '';
    if (tagName.isEmpty) return null;

    if (!isNewerVersion(currentVersion, tagName)) return null;

    final releasePageUrl = (data['html_url'] as String?)?.trim() ??
        'https://github.com/$kGithubRepository/releases/latest';
    final releaseNotes = (data['body'] as String?)?.trim() ?? '';
    final publishedRaw = data['published_at'] as String?;
    final publishedAt =
        publishedRaw != null ? DateTime.tryParse(publishedRaw) : null;

    // Prefer attached .apk asset for direct tablet installation; fallback to release page
    var downloadUrl = releasePageUrl;
    final assets = data['assets'];
    if (assets is List) {
      for (final asset in assets) {
        if (asset is Map<String, dynamic>) {
          final name = (asset['name'] as String?)?.toLowerCase() ?? '';
          final url = (asset['browser_download_url'] as String?)?.trim() ?? '';
          if (name.endsWith('.apk') && url.isNotEmpty) {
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
      publishedAt: publishedAt,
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
