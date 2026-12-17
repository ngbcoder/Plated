import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

/// A newer Castiron release available on GitHub.
class AvailableUpdate {
  const AvailableUpdate({
    required this.versionLabel,
    required this.releaseUrl,
    this.downloadUrl,
  });

  /// Release tag, e.g. "v1.1.0".
  final String versionLabel;
  final String releaseUrl;

  /// Direct APK asset URL (arm64 preferred), when present.
  final String? downloadUrl;
}

/// Checks GitHub Releases for a newer signed Castiron build so the app
/// can tell the user an update is available instead of silently
/// staying behind. Plain Dart (injectable HTTP) for unit testing.
class UpdateChecker {
  UpdateChecker({http.Client? httpClient})
    : _client = httpClient ?? http.Client();

  final http.Client _client;

  static const String defaultRepo = 'ngbcoder/Castiron';

  Future<AvailableUpdate?> checkLatest({
    required String currentVersion,
    String repo = defaultRepo,
  }) async {
    try {
      final response = await _client.get(
        Uri.parse('https://api.github.com/repos/$repo/releases/latest'),
        headers: {
          'Accept': 'application/vnd.github+json',
          'User-Agent': 'Castiron/1.0 (https://github.com/ngbcoder/Castiron)',
        },
      );
      if (response.statusCode != 200) return null;
      final decoded = json.decode(response.body);
      if (decoded is! Map<String, dynamic>) return null;
      final tag = decoded['tag_name'] as String?;
      if (tag == null || !isNewerVersion(tag, currentVersion)) return null;

      String? downloadUrl;
      final assets = decoded['assets'];
      if (assets is List) {
        for (final asset in assets) {
          if (asset is Map<String, dynamic>) {
            final name = (asset['name'] as String? ?? '').toLowerCase();
            final url = asset['browser_download_url'] as String?;
            if (url == null) continue;
            if (name.contains('arm64') && name.endsWith('.apk')) {
              downloadUrl = url;
              break;
            }
            downloadUrl ??= name.endsWith('.apk') ? url : null;
          }
        }
      }

      return AvailableUpdate(
        versionLabel: tag,
        releaseUrl: decoded['html_url'] as String? ?? '',
        downloadUrl: downloadUrl,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Compares dotted version strings ("v1.2.0", "1.0.0+2"): returns true
/// when [candidate] is strictly newer than [current]. Build metadata
/// after '+' is ignored.
bool isNewerVersion(String candidate, String current) {
  int compareParts(List<int> a, List<int> b) {
    final len = a.length > b.length ? a.length : b.length;
    for (var i = 0; i < len; i++) {
      final av = i < a.length ? a[i] : 0;
      final bv = i < b.length ? b[i] : 0;
      if (av != bv) return av > bv ? 1 : -1;
    }
    return 0;
  }

  List<int> parse(String version) {
    final core = version.trim().replaceFirst(
      RegExp(r'^v', caseSensitive: false),
      '',
    );
    final main = core.split('+').first;
    return main
        .split('.')
        .map((part) => int.tryParse(part.trim()) ?? 0)
        .toList();
  }

  return compareParts(parse(candidate), parse(current)) > 0;
}

final updateCheckerProvider = Provider<UpdateChecker>((ref) {
  return UpdateChecker();
});
