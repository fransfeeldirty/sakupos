import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seporsi_mini_pos/core/utils/issue_reporter.dart';

void main() {
  setUp(AppErrorLog.clear);

  test('AppErrorLog caps stored entries at maxEntries (ring buffer)', () {
    for (var i = 1; i <= 15; i++) {
      AppErrorLog.record('flutter', 'Error #$i');
    }

    expect(AppErrorLog.count, AppErrorLog.maxEntries);
    expect(AppErrorLog.entries.first.message, contains('Error #6'));
    expect(AppErrorLog.entries.last.message, contains('Error #15'));
  });

  test('buildGithubIssueUri builds pre-filled bug report URL with device info & local error logs', () {
    AppErrorLog.record('platform', 'StateError: test crash');

    final uri = buildGithubIssueUri(
      appVersion: '1.0.6',
      platformLabel: detectPlatformLabel(
        platformOverride: TargetPlatform.android,
        isWebOverride: false,
      ),
      screenSize: '1280x800',
    );

    expect(uri.host, 'github.com');
    expect(uri.path, '/harismuda/sakupos/issues/new');
    expect(uri.queryParameters['labels'], 'bug');
    expect(uri.queryParameters['title'], '[Bug]: ');
    final body = uri.queryParameters['body']!;
    expect(body, contains('v1.0.6'));
    expect(body, contains('Android'));
    expect(body, contains('1280x800'));
    expect(body, contains('StateError: test crash'));
  });

  test('buildGithubIssueUri builds pre-filled feature request URL', () {
    final uri = buildGithubIssueUri(
      appVersion: '1.0.6',
      platformLabel: 'Windows Desktop',
      screenSize: '1280x800',
      isFeatureRequest: true,
    );

    expect(uri.path, '/harismuda/sakupos/issues/new');
    expect(uri.queryParameters['labels'], 'enhancement');
    expect(uri.queryParameters['title'], '[Feature]: ');
  });
}
