// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme/app_shape.dart';

/// Floating Kitchen Toolbar scaffolding for Cook Mode (Phase 2):
/// houses quick actions for TTS narration, recipe scaling, active timers, and wake lock.
class FloatingKitchenToolbar extends StatelessWidget {
  final VoidCallback? onTtsToggle;
  final VoidCallback? onScaleTap;
  final VoidCallback? onTimersTap;
  final VoidCallback? onWakelockToggle;
  final bool isTtsActive;
  final bool isWakelockActive;
  final int activeTimerCount;

  const FloatingKitchenToolbar({
    super.key,
    this.onTtsToggle,
    this.onScaleTap,
    this.onTimersTap,
    this.onWakelockToggle,
    this.isTtsActive = false,
    this.isWakelockActive = true,
    this.activeTimerCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Material(
      color: scheme.surfaceContainerHighest,
      borderRadius: CastironShapes.toolbarBorderRadius,
      elevation: 6,
      shadowColor: scheme.shadow.withValues(alpha: 0.2),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: CastironShapes.toolbarHeight,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Wake Lock Button
              IconButton(
                onPressed: onWakelockToggle,
                icon: Icon(
                  isWakelockActive ? Icons.lock_outline : Icons.lock_open,
                  color: isWakelockActive
                      ? scheme.primary
                      : scheme.onSurfaceVariant,
                ),
                tooltip: isWakelockActive
                    ? 'Wake lock active'
                    : 'Wake lock disabled',
              ),
              const VerticalDivider(indent: 12, endIndent: 12, width: 1),

              // TTS Narration Button
              IconButton(
                onPressed: onTtsToggle,
                icon: Icon(
                  isTtsActive ? Icons.volume_up : Icons.volume_off,
                  color: isTtsActive ? scheme.primary : scheme.onSurfaceVariant,
                ),
                tooltip: 'Read step aloud (TTS)',
              ),
              const VerticalDivider(indent: 12, endIndent: 12, width: 1),

              // Scale Button
              IconButton(
                onPressed: onScaleTap,
                icon: Icon(Icons.straighten, color: scheme.onSurfaceVariant),
                tooltip: 'Scale ingredients / units',
              ),
              const VerticalDivider(indent: 12, endIndent: 12, width: 1),

              // Active Timers Tray Badge Button
              IconButton(
                onPressed: onTimersTap,
                icon: Badge.count(
                  count: activeTimerCount,
                  isLabelVisible: activeTimerCount > 0,
                  child: Icon(
                    Icons.timer_outlined,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                tooltip: 'Active timers',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
