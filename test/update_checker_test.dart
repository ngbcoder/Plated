import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:castiron/data/update_checker.dart';

void main() {
  group('isNewerVersion', () {
    test('compares dotted versions ignoring leading v and build metadata', () {
      expect(isNewerVersion('v1.1.0', '1.0.0'), isTrue);
      expect(isNewerVersion('1.0.1', '1.0.0'), isTrue);
      expect(isNewerVersion('2.0', '1.9.9'), isTrue);
      expect(isNewerVersion('v1.0.0', '1.0.0'), isFalse);
      expect(isNewerVersion('1.0.0+5', '1.0.0+2'), isFalse);
      expect(isNewerVersion('0.9.9', '1.0.0'), isFalse);
    });
  });

  group('UpdateChecker.checkLatest', () {
    test('returns the arm64 APK download for a newer release', () async {
      final client = MockClient((request) async {
        expect(
          request.url.toString(),
          'https://api.github.com/repos/ngbcoder/Castiron/releases/latest',
        );
        return http.Response(
          json.encode({
            'tag_name': 'v1.1.0',
            'html_url':
                'https://github.com/ngbcoder/Castiron/releases/tag/v1.1.0',
            'assets': [
              {
                'name': 'app-release.apk',
                'browser_download_url': 'https://example.com/universal.apk',
              },
              {
                'name': 'app-arm64-v8a-release.apk',
                'browser_download_url': 'https://example.com/arm64.apk',
              },
            ],
          }),
          200,
        );
      });

      final update = await UpdateChecker(httpClient: client)
          .checkLatest(currentVersion: '1.0.0');

      expect(update, isNotNull);
      expect(update!.versionLabel, 'v1.1.0');
      expect(update.downloadUrl, 'https://example.com/arm64.apk');
      expect(update.releaseUrl, contains('/releases/tag/v1.1.0'));
    });

    test('returns null when already current or request fails', () async {
      final current = MockClient((request) async {
        return http.Response(
          json.encode({'tag_name': 'v1.0.0', 'assets': []}),
          200,
        );
      });
      expect(
        await UpdateChecker(httpClient: current)
            .checkLatest(currentVersion: '1.0.0'),
        isNull,
      );

      final failing = MockClient((request) async {
        return http.Response('nope', 503);
      });
      expect(
        await UpdateChecker(httpClient: failing)
            .checkLatest(currentVersion: '1.0.0'),
        isNull,
      );
    });
  });
}
