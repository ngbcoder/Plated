// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart' as mui;

import 'app_shape.dart';
import 'app_typography.dart';
import 'palette.dart';

/// Light/dark schemes derived from the culinary seed palette.
abstract final class CastironColorSchemes {
  static ColorScheme culinaryLight() => ColorScheme.fromSeed(
    seedColor: CastironColors.tomato,
    brightness: Brightness.light,
    primary: CastironColors.tomato,
    secondary: CastironColors.sage,
    tertiary: CastironColors.saffron,
    surface: CastironColors.cream,
    outline: CastironColors.parchment,
  );

  static ColorScheme culinaryDark() => ColorScheme.fromSeed(
    seedColor: CastironColors.tomato,
    brightness: Brightness.dark,
    primary: CastironColors.tomato,
    secondary: CastironColors.sage,
    tertiary: CastironColors.saffron,
    surface: CastironColors.charcoal,
  );
}

/// Resolved light/dark [ThemeData] pair for the app.
class AppThemes {
  const AppThemes({required this.light, required this.dark});

  final ThemeData light;
  final ThemeData dark;

  /// Culinary-seed themes, used when no system palette is available.
  factory AppThemes.culinary() => AppThemes(
    light: themed(CastironColorSchemes.culinaryLight()),
    dark: themed(CastironColorSchemes.culinaryDark()),
  );

  /// Themes from Android system dynamic color schemes. `dynamic_color`
  /// produces `material_ui` schemes during the SDK's material transition,
  /// so they are converted role-by-role into SDK schemes here.
  factory AppThemes.fromDynamic(
    mui.ColorScheme lightDynamic,
    mui.ColorScheme darkDynamic,
  ) => AppThemes(
    light: themed(sdkSchemeFromDynamic(lightDynamic)),
    dark: themed(sdkSchemeFromDynamic(darkDynamic)),
  );

  static ThemeData themed(ColorScheme scheme) => ThemeData(
    colorScheme: scheme,
    textTheme: CastironTypography.textTheme(scheme.onSurface),
    useMaterial3: true,
    scaffoldBackgroundColor: scheme.surface,
    cardTheme: const CardThemeData(shape: CastironShapes.cardShape),
  );

  /// Copies every (non-deprecated) role from a `material_ui` scheme into
  /// an SDK [ColorScheme] seeded from its primary color.
  static ColorScheme sdkSchemeFromDynamic(mui.ColorScheme dynamic) =>
      ColorScheme.fromSeed(
        seedColor: dynamic.primary,
        brightness: dynamic.brightness,
      ).copyWith(
        error: dynamic.error,
        errorContainer: dynamic.errorContainer,
        inversePrimary: dynamic.inversePrimary,
        inverseSurface: dynamic.inverseSurface,
        onError: dynamic.onError,
        onErrorContainer: dynamic.onErrorContainer,
        onInverseSurface: dynamic.onInverseSurface,
        onPrimary: dynamic.onPrimary,
        onPrimaryContainer: dynamic.onPrimaryContainer,
        onPrimaryFixed: dynamic.onPrimaryFixed,
        onPrimaryFixedVariant: dynamic.onPrimaryFixedVariant,
        onSecondary: dynamic.onSecondary,
        onSecondaryContainer: dynamic.onSecondaryContainer,
        onSecondaryFixed: dynamic.onSecondaryFixed,
        onSecondaryFixedVariant: dynamic.onSecondaryFixedVariant,
        onSurface: dynamic.onSurface,
        onSurfaceVariant: dynamic.onSurfaceVariant,
        onTertiary: dynamic.onTertiary,
        onTertiaryContainer: dynamic.onTertiaryContainer,
        onTertiaryFixed: dynamic.onTertiaryFixed,
        onTertiaryFixedVariant: dynamic.onTertiaryFixedVariant,
        outline: dynamic.outline,
        outlineVariant: dynamic.outlineVariant,
        primary: dynamic.primary,
        primaryContainer: dynamic.primaryContainer,
        primaryFixed: dynamic.primaryFixed,
        primaryFixedDim: dynamic.primaryFixedDim,
        scrim: dynamic.scrim,
        secondary: dynamic.secondary,
        secondaryContainer: dynamic.secondaryContainer,
        secondaryFixed: dynamic.secondaryFixed,
        secondaryFixedDim: dynamic.secondaryFixedDim,
        shadow: dynamic.shadow,
        surface: dynamic.surface,
        surfaceBright: dynamic.surfaceBright,
        surfaceContainer: dynamic.surfaceContainer,
        surfaceContainerHigh: dynamic.surfaceContainerHigh,
        surfaceContainerHighest: dynamic.surfaceContainerHighest,
        surfaceContainerLow: dynamic.surfaceContainerLow,
        surfaceContainerLowest: dynamic.surfaceContainerLowest,
        surfaceDim: dynamic.surfaceDim,
        surfaceTint: dynamic.surfaceTint,
        tertiary: dynamic.tertiary,
        tertiaryContainer: dynamic.tertiaryContainer,
        tertiaryFixed: dynamic.tertiaryFixed,
        tertiaryFixedDim: dynamic.tertiaryFixedDim,
      );
}
