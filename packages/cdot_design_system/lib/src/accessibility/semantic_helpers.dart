import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

/// Semantic helpers consistent across the app.
///
/// Prefer these over ad-hoc `Semantics` configurations inside feature code —
/// screens stay legible and reviewers can rely on identical announcement
/// behaviour between screens.
abstract final class SemanticHelpers {
  /// Announce a dynamic content change (e.g. "Loading apps", "3 items
  /// updated"). Use sparingly — over-announcing degrades screen-reader UX.
  static void announce(BuildContext context, String message) {
    SemanticsService.announce(message, Directionality.of(context));
  }

  /// Wrap [child] so it is exposed as a heading to assistive tech.
  static Widget heading(Widget child) {
    return Semantics(header: true, child: child);
  }

  /// Marks a widget as decorative — screen readers will skip it entirely.
  static Widget decorative(Widget child) {
    return ExcludeSemantics(child: child);
  }
}
