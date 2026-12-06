import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'update_checker.dart';

/// Optional free Cloudflare Worker relay URL (`cloudflare-worker/issue-relay.js`).
/// When configured (e.g. `https://sakupos-issues.<subdomain>.workers.dev`),
/// users can submit Bug Reports & Feature Requests directly inside SakuPOS
/// without needing a GitHub account. When empty, falls back to pre-filled GitHub URL.
const String kIssueRelayEndpoint =
    'https://sakupos-issues.fox-mulder172.workers.dev';

bool get isIssueRelayConfigured => kIssueRelayEndpoint.trim().isNotEmpty;

class IssueSubmitResult {
  const IssueSubmitResult({
    required this.issueNumber,
    required this.issueUrl,
  });

  final int issueNumber;
  final String issueUrl;
}

class IssueSubmitException implements Exception {
  const IssueSubmitException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Lightweight in-memory record of a locally captured runtime error.
class AppErrorEntry {
  const AppErrorEntry({
    required this.timestamp,
    required this.source,
    required this.message,
  });

  final DateTime timestamp;
  final String source;
  final String message;

  String toLogLine() {
    final ts = timestamp.toIso8601String();
    final clean = message.replaceAll(RegExp(r'\s+'), ' ').trim();
    final clipped = clean.length > 220 ? '${clean.substring(0, 220)}...' : clean;
    return '[$ts][$source] $clipped';
  }
}

/// Offline-safe local ring buffer storing the latest runtime errors so users
/// can attach diagnostics cleanly to a GitHub Issue when online.
class AppErrorLog {
  AppErrorLog._();

  static const int maxEntries = 10;
  static final ListQueue<AppErrorEntry> _entries = ListQueue<AppErrorEntry>();
  static bool _installed = false;

  static List<AppErrorEntry> get entries => List.unmodifiable(_entries);
  static int get count => _entries.length;

  static void record(String source, Object error, [StackTrace? stack]) {
    final firstFrame = _extractFirstAppFrame(stack);
    final raw = firstFrame == null ? '$error' : '$error ($firstFrame)';
    _entries.addLast(
      AppErrorEntry(
        timestamp: DateTime.now().toUtc(),
        source: source,
        message: raw,
      ),
    );
    while (_entries.length > maxEntries) {
      _entries.removeFirst();
    }
  }

  static void clear() => _entries.clear();

  static String formatRecentLogs({int maxChars = 1400}) {
    if (_entries.isEmpty) return '';
    final buf = StringBuffer();
    var chars = 0;
    for (final entry in _entries.toList().reversed) {
      final line = entry.toLogLine();
      if (chars + line.length > maxChars) break;
      buf.writeln(line);
      chars += line.length;
    }
    return buf.toString().trim();
  }

  /// Installs non-intrusive Flutter & Platform error hooks once at app startup.
  static void installGlobalHandlers() {
    if (_installed) return;
    _installed = true;

    final prevFlutterOnError = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      record('flutter', details.exception, details.stack);
      if (prevFlutterOnError != null) {
        prevFlutterOnError(details);
      } else {
        FlutterError.presentError(details);
      }
    };

    final prevPlatformOnError = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      record('platform', error, stack);
      return prevPlatformOnError?.call(error, stack) ?? false;
    };
  }

  static String? _extractFirstAppFrame(StackTrace? stack) {
    if (stack == null) return null;
    for (final line in stack.toString().split('\n')) {
      final trimmed = line.trim();
      if (trimmed.contains('package:seporsi_mini_pos/')) {
        return trimmed.length > 100 ? trimmed.substring(0, 100) : trimmed;
      }
    }
    return null;
  }
}

String detectPlatformLabel({TargetPlatform? platformOverride, bool? isWebOverride}) {
  final isWeb = isWebOverride ?? kIsWeb;
  if (isWeb) return 'Web Browser';
  final platform = platformOverride ?? defaultTargetPlatform;
  return switch (platform) {
    TargetPlatform.android => 'Android',
    TargetPlatform.windows => 'Windows Desktop',
    TargetPlatform.macOS => 'macOS Desktop',
    TargetPlatform.linux => 'Linux Desktop',
    TargetPlatform.iOS => 'iOS',
    TargetPlatform.fuchsia => 'Fuchsia',
  };
}

/// Submits a bug report or feature request directly from SakuPOS through the
/// free Cloudflare Worker relay (no GitHub account or in-app token needed).
Future<IssueSubmitResult> submitIssueViaRelay({
  required String title,
  required String description,
  required String appVersion,
  required String screenSize,
  String contact = '',
  bool isFeatureRequest = false,
  String? endpointOverride,
  http.Client? client,
}) async {
  final endpoint = (endpointOverride ?? kIssueRelayEndpoint).trim();
  if (endpoint.isEmpty) {
    throw const IssueSubmitException('Endpoint relay laporan belum dikonfigurasi.');
  }

  final cleanTitle = title.trim();
  final cleanDesc = description.trim();
  if (cleanTitle.length < 3) {
    throw const IssueSubmitException('Judul laporan minimal 3 karakter.');
  }
  if (cleanDesc.length < 5) {
    throw const IssueSubmitException('Deskripsi laporan minimal 5 karakter.');
  }

  final ownClient = client == null;
  final httpClient = client ?? http.Client();
  try {
    final resp = await httpClient
        .post(
          Uri.parse(endpoint),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'type': isFeatureRequest ? 'feature' : 'bug',
            'title': cleanTitle,
            'description': cleanDesc,
            'contact': contact.trim(),
            'appVersion': appVersion,
            'platform': detectPlatformLabel(),
            'screenSize': screenSize,
            'logs': isFeatureRequest ? '' : AppErrorLog.formatRecentLogs(),
          }),
        )
        .timeout(const Duration(seconds: 15));

    final decoded = jsonDecode(resp.body);
    if (resp.statusCode == 200 &&
        decoded is Map<String, dynamic> &&
        decoded['ok'] == true) {
      return IssueSubmitResult(
        issueNumber: (decoded['issueNumber'] as num?)?.toInt() ?? 0,
        issueUrl: (decoded['issueUrl'] as String?) ?? '',
      );
    }

    final serverErr = decoded is Map<String, dynamic>
        ? (decoded['error'] as String?) ?? 'Gagal mengirim laporan.'
        : 'Gagal mengirim laporan (HTTP ${resp.statusCode}).';
    throw IssueSubmitException(serverErr);
  } on IssueSubmitException {
    rethrow;
  } catch (_) {
    throw const IssueSubmitException(
      'Gagal terhubung ke server laporan. Pastikan perangkat terhubung ke internet.',
    );
  } finally {
    if (ownClient) {
      httpClient.close();
    }
  }
}

/// Builds a pre-filled GitHub New Issue URL for `harismuda/sakupos`.
Uri buildGithubIssueUri({
  required String appVersion,
  required String platformLabel,
  required String screenSize,
  String? customTitle,
  String? customDescription,
  String? contact,
  List<AppErrorEntry>? recentErrors,
  bool isFeatureRequest = false,
}) {
  final errors = recentErrors ?? AppErrorLog.entries;
  final titlePrefix = isFeatureRequest ? '[Feature]: ' : '[Bug]: ';
  final fullTitle =
      customTitle != null && customTitle.trim().isNotEmpty
          ? '$titlePrefix${customTitle.trim()}'
          : titlePrefix;

  if (isFeatureRequest) {
    final buf = StringBuffer()
      ..writeln('### Usulan Fitur / Kebutuhan UMKM')
      ..writeln(
        customDescription != null && customDescription.trim().isNotEmpty
            ? customDescription.trim()
            : '<!-- Jelaskan kebutuhan operasional yang ingin dibantu -->',
      );
    if (contact != null && contact.trim().isNotEmpty) {
      buf
        ..writeln()
        ..writeln('**Kontak:** ${contact.trim()}');
    }
    return Uri.https(
      'github.com',
      '/$kReleaseRepository/issues/new',
      {
        'labels': 'enhancement',
        'title': fullTitle,
        'body': buf.toString(),
      },
    );
  }

  final buf = StringBuffer()
    ..writeln('### Deskripsi Masalah')
    ..writeln(
      customDescription != null && customDescription.trim().isNotEmpty
          ? customDescription.trim()
          : '<!-- Jelaskan kendala/bug yang Anda alami -->',
    )
    ..writeln()
    ..writeln('### Info Perangkat (Otomatis)')
    ..writeln('- **Versi SakuPOS:** v$appVersion')
    ..writeln('- **Platform:** $platformLabel')
    ..writeln('- **Resolusi Layar:** $screenSize');

  if (contact != null && contact.trim().isNotEmpty) {
    buf.writeln('- **Kontak Pelapor:** ${contact.trim()}');
  }

  if (errors.isNotEmpty) {
    buf
      ..writeln()
      ..writeln('### Log Error Lokal Terakhir (${errors.length})')
      ..writeln('```text');
    var chars = 0;
    for (final entry in errors.reversed) {
      final line = entry.toLogLine();
      if (chars + line.length > 900) break;
      buf.writeln(line);
      chars += line.length;
    }
    buf.writeln('```');
  }

  return Uri.https(
    'github.com',
    '/$kReleaseRepository/issues/new',
    {
      'labels': 'bug',
      'title': fullTitle,
      'body': buf.toString(),
    },
  );
}

Future<bool> openGithubIssueReport({
  required String appVersion,
  required String screenSize,
  String? customTitle,
  String? customDescription,
  String? contact,
  bool isFeatureRequest = false,
}) async {
  final uri = buildGithubIssueUri(
    appVersion: appVersion,
    platformLabel: detectPlatformLabel(),
    screenSize: screenSize,
    customTitle: customTitle,
    customDescription: customDescription,
    contact: contact,
    isFeatureRequest: isFeatureRequest,
  );
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}
