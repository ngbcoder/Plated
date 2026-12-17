import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

/// Physics-based spring motion and haptic orchestration from design.md.
/// No linear mechanical transitions: touch dismissals, list reordering, and
/// Cook Mode step changes run on this spring.
abstract final class CastironMotion {
  /// Mass-spring-damper configuration: mass 1.0, stiffness 180, damping 22.
  static const SpringDescription spring = SpringDescription(
    mass: 1.0,
    stiffness: 180.0,
    damping: 22.0,
  );

  /// Small state changes (chips, toggles).
  static const Duration fast = Duration(milliseconds: 150);

  /// Step transitions and sheet movement.
  static const Duration medium = Duration(milliseconds: 300);

  /// Large container transforms (toolbar morphs).
  static const Duration slow = Duration(milliseconds: 450);

  /// Creates a spring simulation from [start] to [end] for use with
  /// `AnimationController.animateWith`.
  static SpringSimulation createSpring({
    required double start,
    required double end,
    double velocity = 0,
  }) => SpringSimulation(spring, start, end, velocity);
}

/// Localized tactile feedback mapped to kitchen interactions.
abstract final class CastironHaptics {
  /// Checkbox toggles, grocery check-offs.
  static Future<void> checkboxToggle() => HapticFeedback.mediumImpact();

  /// Countdown/timer completions.
  static Future<void> countdownComplete() => HapticFeedback.heavyImpact();

  /// Subtle tick while drag-reordering the meal grid.
  static Future<void> dragTick() => HapticFeedback.selectionClick();
}
