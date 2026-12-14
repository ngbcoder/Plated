import 'dart:ui' show Brightness;

import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_theme.dart';

/// Android Monet system palette, or null before Android 12 / while loading.
final systemCorePaletteProvider = FutureProvider(
  (ref) => DynamicColorPlugin.getCorePalette(),
);

/// Light/dark themes resolved from the system palette with culinary
/// fallback. While the palette loads this yields the culinary themes.
final appThemesProvider = Provider<AppThemes>((ref) {
  final palette = ref.watch(systemCorePaletteProvider).value;
  if (palette == null) return AppThemes.culinary();
  return AppThemes.fromDynamic(
    palette.toColorScheme(),
    palette.toColorScheme(brightness: Brightness.dark),
  );
});
