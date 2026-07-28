import 'package:flutter/widgets.dart';

/// Window size classes, following the Material 3 canonical breakpoints.
///
/// The app is phone-first, but a managed fleet includes tablets and phones held
/// in landscape, so layouts pick a class and *rethink* the composition rather
/// than stretching the portrait one across the extra width.
enum AppWindowClass {
  /// Phone portrait, and small phones in landscape. < 600dp.
  compact,

  /// Large phone landscape, small tablet portrait. 600–899dp.
  medium,

  /// Tablet landscape and larger. >= 900dp.
  expanded,
}

abstract final class AppBreakpoints {
  static const double medium = 600;
  static const double expanded = 900;

  /// Widest a single reading column ever gets. Beyond this, layouts centre
  /// themselves instead of letting line lengths run past comfortable measure.
  static const double maxContentWidth = 760;

  static AppWindowClass classOf(double width) {
    if (width >= expanded) return AppWindowClass.expanded;
    if (width >= medium) return AppWindowClass.medium;
    return AppWindowClass.compact;
  }

  /// Window class of the nearest [MediaQuery].
  static AppWindowClass of(BuildContext context) =>
      classOf(MediaQuery.sizeOf(context).width);

  /// Horizontal page gutter for a window class — space grows with the window
  /// so content never sits flush against a wide edge.
  static double gutter(AppWindowClass window) {
    switch (window) {
      case AppWindowClass.compact:
        return 20;
      case AppWindowClass.medium:
        return 28;
      case AppWindowClass.expanded:
        return 40;
    }
  }

  /// True when the window is short enough that tall hero blocks should
  /// collapse — chiefly a phone turned to landscape.
  static bool isShort(BuildContext context) =>
      MediaQuery.sizeOf(context).height < 560;
}
