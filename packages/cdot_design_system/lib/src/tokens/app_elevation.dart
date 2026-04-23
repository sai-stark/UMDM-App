import 'package:flutter/material.dart';

/// Subtle elevation tokens. We prefer borders on light surfaces over drop
/// shadows for a more refined, gov-appropriate look.
abstract final class AppElevation {
  static const double flat = 0;
  static const double card = 1;
  static const double stickyHeader = 2;
  static const double modal = 3;

  static List<BoxShadow> cardShadowLight() => const [
        BoxShadow(
          color: Color(0x0F000000),
          blurRadius: 3,
          offset: Offset(0, 1),
        ),
      ];

  static List<BoxShadow> stickyHeaderShadowLight() => const [
        BoxShadow(
          color: Color(0x14000000),
          blurRadius: 6,
          offset: Offset(0, 2),
        ),
      ];

  static List<BoxShadow> modalShadowLight() => const [
        BoxShadow(
          color: Color(0x1F000000),
          blurRadius: 12,
          offset: Offset(0, 4),
        ),
      ];

  /// On dark surfaces we use a subtle highlight-on-top rather than shadows.
  static List<BoxShadow> cardShadowDark() => const [
        BoxShadow(
          color: Color(0x40000000),
          blurRadius: 2,
          offset: Offset(0, 1),
        ),
      ];
}
