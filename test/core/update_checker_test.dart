import 'dart:convert';

import 'package:flutter/foundation.dart';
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
    test('reads static version.json manifest directly without hitting API rate limits', () async {
      final client = MockClient((request) async {
        expect(request.url.toString(), kReleaseManifestUrl);
        return http.Response(
          jsonEncode({
            'version': '1.0.3',
            'tag': 'v1.0.3',
            'apk_url':
                'https://github.com/harismuda/seporsi-pos-releases/releases/download/v1.0.3/seporsi-mini-pos-v1.0.3.apk',
            'release_url':
                'https://github.com/harismuda/seporsi-pos-releases/releases/tag/v1.0.3',
            'notes': '- Bersihkan seed awal hanya 1 superadmin',
            'published_at': '2026-12-04T15:00:00Z',
          }),
          200,
        );
      });

      final info = await checkLatestGithubRelease(
        client: client,
        currentVersionOverride: '1.0.0',
        preferManifestOverride: true,
        platformOverride: TargetPlatform.android,
      );

      expect(info, isNotNull);
      expect(info!.currentVersion, '1.0.0');
      expect(info.latestVersion, '1.0.3');
      expect(info.tagName, 'v1.0.3');
      expect(info.downloadUrl, endsWith('seporsi-mini-pos-v1.0.3.apk'));
    });

    test('selects Windows ZIP URL from version.json when running on Windows Desktop', () async {
      final client = MockClient((request) async {
        expect(request.url.toString(), kReleaseManifestUrl);
        return http.Response(
          jsonEncode({
            'version': '1.0.6',
            'tag': 'v1.0.6',
            'apk_url':
                'https://github.com/harismuda/seporsi-pos-releases/releases/download/v1.0.6/seporsi-mini-pos-v1.0.6.apk',
            'windows_url':
                'https://github.com/harismuda/seporsi-pos-releases/releases/download/v1.0.6/seporsi-mini-pos-v1.0.6-windows-x64.zip',
            'release_url':
                'https://github.com/harismuda/seporsi-pos-releases/releases/tag/v1.0.6',
            'notes': '- Dukungan Windows Desktop',
          }),
          200,
        );
      });

      final info = await checkLatestGithubRelease(
        client: client,
        currentVersionOverride: '1.0.5',
        preferManifestOverride: true,
        platformOverride: TargetPlatform.windows,
      );

      expect(info, isNotNull);
      expect(info!.downloadUrl, endsWith('seporsi-mini-pos-v1.0.6-windows-x64.zip'));
    });

    test('falls back to GitHub Releases API when version.json is missing', () async {
      final client = MockClient((request) async {
        if (request.url.toString() == kReleaseManifestUrl) {
          return http.Response('Not Found', 404);
        }
        expect(request.url.toString(), kGithubLatestReleaseUrl);
        return http.Response(
          jsonEncode({
            'tag_name': 'v1.0.2',
            'html_url':
                'https://github.com/harismuda/seporsi-pos-releases/releases/tag/v1.0.2',
            'body': '- Perbaikan tampilan tabel CMS',
            'published_at': '2026-12-04T10:30:00Z',
            'assets': [
              {
                'name': 'seporsi-mini-pos-v1.0.2.apk',
                'browser_download_url':
                    'https://github.com/harismuda/seporsi-pos-releases/releases/download/v1.0.2/seporsi-mini-pos-v1.0.2.apk',
              },
            ],
          }),
          200,
        );
      });

      final info = await checkLatestGithubRelease(
        client: client,
        currentVersionOverride: '1.0.0',
        preferManifestOverride: true,
        platformOverride: TargetPlatform.android,
      );

      expect(info, isNotNull);
      expect(info!.latestVersion, '1.0.2');
      expect(info.downloadUrl, endsWith('.apk'));
    });

    test('returns null when already on latest version', () async {
      final client = MockClient((_) async {
        return http.Response(
          jsonEncode({
            'version': '1.0.0',
            'tag': 'v1.0.0',
            'apk_url': '',
            'release_url': '',
            'notes': '',
          }),
          200,
        );
      });

      final info = await checkLatestGithubRelease(
        client: client,
        currentVersionOverride: '1.0.0',
        preferManifestOverride: true,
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
        preferManifestOverride: true,
      );
      expect(info, isNull);
    });
  });
}
