/// 4pt spacing scale. Always import from here — never use magic numbers.
abstract final class AppSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 40;
  static const double huge = 48;
  static const double giant = 64;

  /// Minimum touch target dimension. Never render an interactive element
  /// smaller than this, even if the visual is smaller — wrap it in padding.
  static const double minTouchTarget = 48;

  /// Minimum spacing between adjacent interactive elements.
  static const double minTouchSeparation = 8;
}
