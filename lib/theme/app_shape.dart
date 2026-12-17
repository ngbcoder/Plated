import 'package:flutter/painting.dart';

/// Expressive shape tokens: generous radii and the 56dp floating pill
/// toolbar from design.md.
abstract final class CastironShapes {
  /// Primary cards (recipe hero items, active step boxes): 24dp.
  static const double cardRadius = 24;

  /// Hero cards and featured banners: 28dp.
  static const double heroRadius = 28;

  /// Dialog sheets, bottom sheets, action drawers: 32dp top corners.
  static const double sheetTopRadius = 32;

  /// Floating kitchen toolbar height: 56dp.
  static const double toolbarHeight = 56;

  /// Floating kitchen toolbar corner radius: 28dp (fully pill-shaped).
  static const double toolbarRadius = 28;

  static const BorderRadius cardBorderRadius = BorderRadius.all(
    Radius.circular(cardRadius),
  );

  static const BorderRadius heroBorderRadius = BorderRadius.all(
    Radius.circular(heroRadius),
  );

  static const BorderRadius sheetTopBorderRadius = BorderRadius.vertical(
    top: Radius.circular(sheetTopRadius),
  );

  static const BorderRadius toolbarBorderRadius = BorderRadius.all(
    Radius.circular(toolbarRadius),
  );

  static const RoundedRectangleBorder cardShape = RoundedRectangleBorder(
    borderRadius: cardBorderRadius,
  );

  static const RoundedRectangleBorder heroShape = RoundedRectangleBorder(
    borderRadius: heroBorderRadius,
  );

  static const RoundedRectangleBorder toolbarShape = RoundedRectangleBorder(
    borderRadius: toolbarBorderRadius,
  );
}
