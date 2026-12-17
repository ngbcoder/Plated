// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

/// The Plated wordmark ("plated." with its tomato dot), rasterised from
/// the supplied `logos/plated-wordmark.svg` at 3x (1176×390).
///
/// A cream-on-transparent variant is used on dark themes so the mark
/// stays legible: charcoal letters become cream and the dot becomes
/// saffron, matching `logos/plated-lockup-dark.svg`.
class PlatedWordmark extends StatelessWidget {
  const PlatedWordmark({super.key, this.height = 26});

  /// Display height in logical pixels; width follows the 392:130
  /// aspect ratio of the artwork.
  final double height;

  static const String lightAsset = 'assets/branding/castiron-wordmark.png';
  static const String darkAsset = 'assets/branding/castiron-wordmark-dark.png';

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Image.asset(
      isDark ? darkAsset : lightAsset,
      height: height,
      fit: BoxFit.contain,
      semanticLabel: 'Castiron',
    );
  }
}
