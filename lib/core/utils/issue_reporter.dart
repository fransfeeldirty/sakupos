import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import 'update_checker.dart';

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
/// can attach diagnostics cleanly to a pre-filled GitHub Issue when online.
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

/// Builds a pre-filled GitHub New Issue URL for `harismuda/sakupos` (zero tokens,
/// zero backend required, 100% free & safe for open-source distribution).
Uri buildGithubIssueUri({
  required String appVersion,
  required String platformLabel,
  required String screenSize,
  List<AppErrorEntry>? recentErrors,
  bool isFeatureRequest = false,
}) {
  final errors = recentErrors ?? AppErrorLog.entries;
  if (isFeatureRequest) {
    const body = '### Masalah / Kebutuhan UMKM\n'
        '<!-- Jelaskan kebutuhan operasional yang ingin dibantu -->\n\n'
        '### Usulan Fitur\n'
        '<!-- Jelaskan ide fitur yang Anda harapkan -->\n';
    return Uri.https(
      'github.com',
      '/$kReleaseRepository/issues/new',
      {
        'labels': 'enhancement',
        'title': '[Feature]: ',
        'body': body,
      },
    );
  }

  final buf = StringBuffer()
    ..writeln('### Deskripsi Masalah')
    ..writeln('<!-- Jelaskan kendala/bug yang Anda alami -->')
    ..writeln()
    ..writeln('### Langkah Reproduksi')
    ..writeln('1. ')
    ..writeln('2. ')
    ..writeln()
    ..writeln('### Info Perangkat (Otomatis)')
    ..writeln('- **Versi SakuPOS:** v$appVersion')
    ..writeln('- **Platform:** $platformLabel')
    ..writeln('- **Resolusi Layar:** $screenSize');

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
      'title': '[Bug]: ',
      'body': buf.toString(),
    },
  );
}

Future<bool> openGithubIssueReport({
  required String appVersion,
  required String screenSize,
  bool isFeatureRequest = false,
}) async {
  final uri = buildGithubIssueUri(
    appVersion: appVersion,
    platformLabel: detectPlatformLabel(),
    screenSize: screenSize,
    isFeatureRequest: isFeatureRequest,
  );
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}
