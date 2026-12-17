// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:castiron/theme/app_motion.dart';
import 'package:castiron/theme/app_shape.dart';
import 'package:castiron/theme/app_theme.dart';
import 'package:castiron/theme/app_typography.dart';
import 'package:castiron/theme/palette.dart';

void main() {
  group('PlatedColors', () {
    test('matches the design.md culinary palette', () {
      expect(PlatedColors.tomato, const Color(0xFFC84B31));
      expect(PlatedColors.sage, const Color(0xFF4E6E58));
      expect(PlatedColors.saffron, const Color(0xFFD99B26));
      expect(PlatedColors.cream, const Color(0xFFFAF7F2));
      expect(PlatedColors.charcoal, const Color(0xFF18181A));
      expect(PlatedColors.parchment, const Color(0xFFE5E2DC));
    });
  });

  group('PlatedColorSchemes', () {
    test('light scheme uses culinary roles on cream', () {
      final scheme = PlatedColorSchemes.culinaryLight();
      expect(scheme.brightness, Brightness.light);
      expect(scheme.primary, PlatedColors.tomato);
      expect(scheme.secondary, PlatedColors.sage);
      expect(scheme.tertiary, PlatedColors.saffron);
      expect(scheme.surface, PlatedColors.cream);
      expect(scheme.outline, PlatedColors.parchment);
    });

    test('dark scheme uses charcoal surface', () {
      final scheme = PlatedColorSchemes.culinaryDark();
      expect(scheme.brightness, Brightness.dark);
      expect(scheme.surface, PlatedColors.charcoal);
      expect(scheme.primary, PlatedColors.tomato);
    });
  });

  group('AppThemes', () {
    test('culinary themes use the seed palette roles', () {
      final themes = AppThemes.culinary();
      expect(themes.light.colorScheme.primary, PlatedColors.tomato);
      expect(themes.light.colorScheme.surface, PlatedColors.cream);
      expect(themes.dark.colorScheme.surface, PlatedColors.charcoal);
      expect(themes.light.useMaterial3, isTrue);
    });
  });

  group('PlatedTypography', () {
    test('display uses Fraunces, body uses Plus Jakarta Sans', () {
      final textTheme = PlatedTypography.textTheme(const Color(0xFF000000));
      expect(textTheme.displayLarge?.fontFamily, 'Fraunces');
      expect(textTheme.headlineSmall?.fontFamily, 'Fraunces');
      expect(textTheme.bodyMedium?.fontFamily, 'PlusJakartaSans');
      expect(textTheme.bodyMedium?.color, const Color(0xFF000000));
    });

    test('numeric tokens have design sizes and tabular figures', () {
      const color = Color(0xFF000000);
      final timer = PlatedTypography.timerCountdown(color);
      expect(timer.fontSize, 48);
      expect(timer.fontFeatures, contains(FontFeature.tabularFigures()));

      expect(PlatedTypography.scaleRatio(color).fontSize, 20);
      expect(PlatedTypography.stepIndicator(color).fontSize, 18);
    });
  });

  group('PlatedShapes', () {
    test('tokens match design radii', () {
      expect(PlatedShapes.cardRadius, 24);
      expect(PlatedShapes.heroRadius, 28);
      expect(PlatedShapes.sheetTopRadius, 32);
      expect(PlatedShapes.toolbarHeight, 56);
      expect(
        PlatedShapes.sheetTopBorderRadius.topLeft,
        const Radius.circular(32),
      );
      expect(PlatedShapes.sheetTopBorderRadius.bottomLeft, Radius.zero);
    });
  });

  group('PlatedMotion', () {
    test('spring matches design physics', () {
      expect(PlatedMotion.spring.mass, 1.0);
      expect(PlatedMotion.spring.stiffness, 180.0);
      expect(PlatedMotion.spring.damping, 22.0);
    });

    test('createSpring starts at the requested offset', () {
      final simulation = PlatedMotion.createSpring(start: 0, end: 100);
      expect(simulation.x(0), closeTo(0, 0.001));
    });
  });
}
