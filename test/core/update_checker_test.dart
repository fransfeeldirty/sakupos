import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:seporsi_mini_pos/core/utils/update_checker.dart';

void main() {
  group('Semver comparison', () {
    test('detects newer major, minor, and patch releases accurately', () {
      expect(isNewerVersion('1.0.0', 'v1.0.1'), isTrue);
      expect(isNewerVersion('1.0.9', 'v1.0.10'), isTrue);
      expect(isNewerVersion('1.0.0+1', 'v1.1.0'), isTrue);
      expect(isNewerVersion('1.9.9', '2.0.0'), isTrue);

      expect(isNewerVersion('1.0.0', 'v1.0.0'), isFalse);
      expect(isNewerVersion('1.2.0', 'v1.1.9'), isFalse);
      expect(isNewerVersion('2.0.0', '1.9.9'), isFalse);
    });
  });

  group('checkLatestGithubRelease', () {
    test('returns AppUpdateInfo with direct APK download URL when newer release exists', () async {
      final client = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'tag_name': 'v1.0.2',
            'html_url':
                'https://github.com/harismuda/project-pos-mobile/releases/tag/v1.0.2',
            'body': '- Perbaikan tampilan tabel CMS\n- Update nama admin default',
            'published_at': '2026-12-04T10:30:00Z',
            'assets': [
              {
                'name': 'seporsi-mini-pos-v1.0.2.apk',
                'browser_download_url':
                    'https://github.com/harismuda/project-pos-mobile/releases/download/v1.0.2/seporsi-mini-pos-v1.0.2.apk',
              },
            ],
          }),
          200,
        );
      });

      final info = await checkLatestGithubRelease(
        client: client,
        currentVersionOverride: '1.0.0',
      );

      expect(info, isNotNull);
      expect(info!.currentVersion, '1.0.0');
      expect(info.latestVersion, '1.0.2');
      expect(info.tagName, 'v1.0.2');
      expect(info.downloadUrl, endsWith('.apk'));
      expect(info.releaseNotes, contains('Perbaikan tampilan tabel CMS'));
    });

    test('returns null when already on latest version', () async {
      final client = MockClient((_) async {
        return http.Response(
          jsonEncode({
            'tag_name': 'v1.0.0',
            'html_url':
                'https://github.com/harismuda/project-pos-mobile/releases/tag/v1.0.0',
            'body': '',
            'assets': [],
          }),
          200,
        );
      });

      final info = await checkLatestGithubRelease(
        client: client,
        currentVersionOverride: '1.0.0',
      );
      expect(info, isNull);
    });

    test('returns null silently when device is offline or API fails', () async {
      final offlineClient = MockClient((_) async {
        throw Exception('No internet connection');
      });

      final info = await checkLatestGithubRelease(
        client: offlineClient,
        currentVersionOverride: '1.0.0',
      );
      expect(info, isNull);
    });
  });
}
