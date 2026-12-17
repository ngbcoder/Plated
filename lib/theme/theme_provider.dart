// ignore_for_file: deprecated_member_use
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_theme.dart';

/// Android Monet system palette, or null before Android 12 / while loading.
final systemCorePaletteProvider = FutureProvider(
  (ref) => DynamicColorPlugin.getCorePalette(),
);

/// Persisted appearance preferences (Settings → Appearance).
final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(() {
  return ThemeModeNotifier();
});

class ThemeModeNotifier extends Notifier<ThemeMode> {
  static const String _key = 'castiron_theme_mode';

  @override
  ThemeMode build() {
    _load();
    return ThemeMode.system;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key);
    if (saved != null) {
      state = ThemeMode.values.firstWhere(
        (mode) => mode.name == saved,
        orElse: () => ThemeMode.system,
      );
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, mode.name);
  }
}

/// Whether Android Monet dynamic color overrides the culinary palette.
final dynamicColorProvider = NotifierProvider<DynamicColorNotifier, bool>(() {
  return DynamicColorNotifier();
});

class DynamicColorNotifier extends Notifier<bool> {
  static const String _key = 'castiron_dynamic_color';

  @override
  bool build() {
    _load();
    return true;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getBool(_key);
    if (saved != null) state = saved;
  }

  Future<void> setEnabled(bool enabled) async {
    state = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, enabled);
  }
}

/// Light/dark themes resolved from the system palette with culinary
/// fallback (or the culinary palette outright when dynamic color is
/// disabled in Settings). While the palette loads this yields the
/// culinary themes.
final appThemesProvider = Provider<AppThemes>((ref) {
  if (!ref.watch(dynamicColorProvider)) {
    return AppThemes.culinary();
  }
  final palette = ref.watch(systemCorePaletteProvider).value;
  if (palette == null) return AppThemes.culinary();
  return AppThemes.fromDynamic(
    palette.toColorScheme(),
    palette.toColorScheme(brightness: Brightness.dark),
  );
});
