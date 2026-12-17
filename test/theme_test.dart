// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:castiron/theme/app_motion.dart';
import 'package:castiron/theme/app_shape.dart';
import 'package:castiron/theme/app_theme.dart';
import 'package:castiron/theme/app_typography.dart';
import 'package:castiron/theme/palette.dart';

void main() {
  group('CastironColors', () {
    test('matches the design.md culinary palette', () {
      expect(CastironColors.tomato, const Color(0xFFC84B31));
      expect(CastironColors.sage, const Color(0xFF4E6E58));
      expect(CastironColors.saffron, const Color(0xFFD99B26));
      expect(CastironColors.cream, const Color(0xFFFAF7F2));
      expect(CastironColors.charcoal, const Color(0xFF18181A));
      expect(CastironColors.parchment, const Color(0xFFE5E2DC));
    });
  });

  group('CastironColorSchemes', () {
    test('light scheme uses culinary roles on cream', () {
      final scheme = CastironColorSchemes.culinaryLight();
      expect(scheme.brightness, Brightness.light);
      expect(scheme.primary, CastironColors.tomato);
      expect(scheme.secondary, CastironColors.sage);
      expect(scheme.tertiary, CastironColors.saffron);
      expect(scheme.surface, CastironColors.cream);
      expect(scheme.outline, CastironColors.parchment);
    });

    test('dark scheme uses charcoal surface', () {
      final scheme = CastironColorSchemes.culinaryDark();
      expect(scheme.brightness, Brightness.dark);
      expect(scheme.surface, CastironColors.charcoal);
      expect(scheme.primary, CastironColors.tomato);
    });
  });

  group('AppThemes', () {
    test('culinary themes use the seed palette roles', () {
      final themes = AppThemes.culinary();
      expect(themes.light.colorScheme.primary, CastironColors.tomato);
      expect(themes.light.colorScheme.surface, CastironColors.cream);
      expect(themes.dark.colorScheme.surface, CastironColors.charcoal);
      expect(themes.light.useMaterial3, isTrue);
    });
  });

  group('CastironTypography', () {
    test('display uses Fraunces, body uses Plus Jakarta Sans', () {
      final textTheme = CastironTypography.textTheme(const Color(0xFF000000));
      expect(textTheme.displayLarge?.fontFamily, 'Fraunces');
      expect(textTheme.headlineSmall?.fontFamily, 'Fraunces');
      expect(textTheme.bodyMedium?.fontFamily, 'PlusJakartaSans');
      expect(textTheme.bodyMedium?.color, const Color(0xFF000000));
    });

    test('numeric tokens have design sizes and tabular figures', () {
      const color = Color(0xFF000000);
      final timer = CastironTypography.timerCountdown(color);
      expect(timer.fontSize, 48);
      expect(timer.fontFeatures, contains(FontFeature.tabularFigures()));

      expect(CastironTypography.scaleRatio(color).fontSize, 20);
      expect(CastironTypography.stepIndicator(color).fontSize, 18);
    });
  });

  group('CastironShapes', () {
    test('tokens match design radii', () {
      expect(CastironShapes.cardRadius, 24);
      expect(CastironShapes.heroRadius, 28);
      expect(CastironShapes.sheetTopRadius, 32);
      expect(CastironShapes.toolbarHeight, 56);
      expect(
        CastironShapes.sheetTopBorderRadius.topLeft,
        const Radius.circular(32),
      );
      expect(CastironShapes.sheetTopBorderRadius.bottomLeft, Radius.zero);
    });
  });

  group('CastironMotion', () {
    test('spring matches design physics', () {
      expect(CastironMotion.spring.mass, 1.0);
      expect(CastironMotion.spring.stiffness, 180.0);
      expect(CastironMotion.spring.damping, 22.0);
    });

    test('createSpring starts at the requested offset', () {
      final simulation = CastironMotion.createSpring(start: 0, end: 100);
      expect(simulation.x(0), closeTo(0, 0.001));
    });
  });
}
