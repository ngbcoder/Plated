// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

/// Dual-font typographic system from design.md:
/// Fraunces variable serif for display/headline, Plus Jakarta Sans for
/// body/label/numeric. Font weights are selected through the variable
/// font `wght` axis so the single bundled variable TTFs cover 600-800.
abstract final class CastironTypography {
  static const String displayFamily = 'Fraunces';
  static const String bodyFamily = 'PlusJakartaSans';

  static TextStyle _display(double size, double weight) => TextStyle(
    fontFamily: displayFamily,
    fontSize: size,
    fontWeight: FontWeight.w400,
    fontVariations: [FontVariation('wght', weight)],
  );

  static TextStyle _body(double size, double weight) => TextStyle(
    fontFamily: bodyFamily,
    fontSize: size,
    fontWeight: FontWeight.w400,
    fontVariations: [FontVariation('wght', weight)],
  );

  /// M3 type scale: Fraunces weights 600-800 on display/headline styles,
  /// Plus Jakarta Sans everywhere else, colored with [onSurface].
  static TextTheme textTheme(Color onSurface) => TextTheme(
    displayLarge: _display(57, 700),
    displayMedium: _display(45, 700),
    displaySmall: _display(36, 650),
    headlineLarge: _display(32, 650),
    headlineMedium: _display(28, 600),
    headlineSmall: _display(24, 600),
    titleLarge: _body(22, 600),
    titleMedium: _body(16, 600),
    titleSmall: _body(14, 600),
    bodyLarge: _body(16, 400),
    bodyMedium: _body(14, 400),
    bodySmall: _body(12, 400),
    labelLarge: _body(14, 600),
    labelMedium: _body(12, 600),
    labelSmall: _body(11, 600),
  ).apply(displayColor: onSurface, bodyColor: onSurface);

  /// 48sp tabular numerals for floating timer countdowns.
  static TextStyle timerCountdown(Color color) => TextStyle(
    fontFamily: bodyFamily,
    fontSize: 48,
    fontWeight: FontWeight.w700,
    fontVariations: const [FontVariation('wght', 700)],
    fontFeatures: const [FontFeature.tabularFigures()],
    height: 1.0,
    color: color,
  );

  /// 20sp bold tabular numerals for recipe scaling ratios.
  static TextStyle scaleRatio(Color color) => TextStyle(
    fontFamily: bodyFamily,
    fontSize: 20,
    fontWeight: FontWeight.w700,
    fontVariations: const [FontVariation('wght', 700)],
    fontFeatures: const [FontFeature.tabularFigures()],
    color: color,
  );

  /// 18sp semi-bold numerals for Cook Mode step indicators.
  static TextStyle stepIndicator(Color color) => TextStyle(
    fontFamily: bodyFamily,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    fontVariations: const [FontVariation('wght', 600)],
    fontFeatures: const [FontFeature.tabularFigures()],
    color: color,
  );
}
