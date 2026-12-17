import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final syncConfigProvider = NotifierProvider<SyncConfigNotifier, String>(() {
  return SyncConfigNotifier();
});

class SyncConfigNotifier extends Notifier<String> {
  static const String _key = 'castiron_vercel_sync_url';
  static const String defaultUrl = 'https://castironapp.vercel.app/api/sync';

  @override
  String build() {
    _load();
    return defaultUrl;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key);
    if (saved != null && saved.trim().isNotEmpty) {
      state = saved.trim();
    }
  }

  Future<void> setUrl(String url) async {
    final cleaned = url.trim().replaceAll(RegExp(r'/+$'), '');
    final finalUrl = cleaned.endsWith('/api/sync')
        ? cleaned
        : '$cleaned/api/sync';

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, finalUrl);
    state = finalUrl;
  }
}
