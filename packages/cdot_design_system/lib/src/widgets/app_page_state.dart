import 'package:flutter/material.dart';

import '../tokens/app_breakpoints.dart';
import '../tokens/app_spacing.dart';
import 'app_button.dart';
import 'app_status_chip.dart';

/// The layout every full-screen state shares: nothing loaded, nothing found,
/// nothing reachable.
///
/// It exists because those states used to be built separately at each call
/// site, and drifted. Home framed its error inside a `ListView` behind a spacer
/// of 20% of the screen height while the record screens centred theirs in the
/// body, so the same "no internet" message landed in a different place
/// depending on which tab you were looking at. One layout means one answer.
///
/// Three properties the hand-rolled versions did not have:
///
/// * **Scrollable.** Centred while the viewport has room, scrolling once it
///   does not. A landscape phone, a large system font, or Devanagari's taller
///   line boxes used to overflow the column; now they scroll. It also means a
///   `RefreshIndicator` wrapping the state still answers a pull, so the gesture
///   a stuck user reaches for is not dead precisely when they are stuck.
/// * **Toned.** The icon takes its colour from [tone] rather than being red by
///   definition. Being offline is not a fault, and painting it in the danger
///   colour spends alarm on something that is merely a fact.
/// * **Responsive.** Gutters follow the window class, and the text column is
///   capped at a comfortable measure instead of a fixed 320.
///
/// Prefer the named wrappers, [AppEmptyState] and [AppErrorView], over building
/// this directly: they carry the meaning, this carries the geometry.
class AppPageState extends StatelessWidget {
  const AppPageState({
    required this.icon,
    required this.title,
    required this.message,
    super.key,
    this.tone = AppStatusTone.neutral,
    this.actionLabel,
    this.onAction,
    this.actionVariant = AppButtonVariant.primary,
  });

  final IconData icon;
  final String title;
  final String message;

  /// Drives the icon's colour and its backdrop. Reserve
  /// [AppStatusTone.danger] for something genuinely broken.
  final AppStatusTone tone;

  final String? actionLabel;
  final VoidCallback? onAction;
  final AppButtonVariant actionVariant;

  /// Widest the text column is allowed to get. Below the page's
  /// [AppBreakpoints.maxContentWidth] on purpose: this is a short centred
  /// message, and a long measure makes centred text hard to track back.
  static const double _measure = 380;

  /// Diameter of the tinted disc behind the icon.
  static const double _disc = 88;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = appToneColors(theme, tone);
    final gutter = AppBreakpoints.gutter(AppBreakpoints.of(context));

    final padding = EdgeInsets.symmetric(
      horizontal: gutter,
      vertical: AppSpacing.xl,
    );

    // A live region so a screen reader announces the change from "loading" to
    // whatever this is. The text and the button keep their own semantics: an
    // error the user cannot hear the retry button on is not an accessible one.
    return Semantics(
      container: true,
      liveRegion: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final column = Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _measure),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Decorative: the title already says what the icon says.
                  //
                  // The disc is a tint of the icon's own colour rather than
                  // the tone's chip background. Those surfaces are mixed for
                  // a 20dp chip; at 88dp `dangerSurfaceDark` becomes a solid
                  // red circle, and `surfaceContainerHighest` all but
                  // vanishes on a white page. One alpha reads correctly at
                  // this size in every tone and both themes.
                  ExcludeSemantics(
                    child: Container(
                      width: _disc,
                      height: _disc,
                      decoration: BoxDecoration(
                        color: colors.foreground.withValues(
                          alpha:
                              theme.brightness == Brightness.dark ? 0.18 : 0.11,
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(icon, size: 36, color: colors.foreground),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    title,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    message,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      height: 1.5,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  if (actionLabel != null && onAction != null) ...[
                    const SizedBox(height: AppSpacing.xl),
                    AppButton(
                      label: actionLabel!,
                      onPressed: onAction,
                      variant: actionVariant,
                    ),
                  ],
                ],
              ),
            ),
          );

          // Embedded in a column or someone else's scrollable (the enrollment
          // handoff screen shows an error under its steps), so it must not
          // open a viewport of its own: an unbounded height would throw.
          if (!constraints.hasBoundedHeight) {
            return Padding(padding: padding, child: column);
          }

          return SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: padding,
            child: ConstrainedBox(
              // Fills the viewport so the column centres in it, and grows past
              // it when the content is taller than the window.
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - AppSpacing.xl * 2)
                    .clamp(0.0, double.infinity),
              ),
              child: column,
            ),
          );
        },
      ),
    );
  }
}
