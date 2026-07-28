import 'package:flutter/material.dart';

import '../tokens/app_breakpoints.dart';
import '../tokens/app_colors.dart';
import '../tokens/app_radii.dart';
import '../tokens/app_spacing.dart';

/// Which composition the skeleton stands in for.
///
/// A loading state that looks nothing like the screen it precedes reads as a
/// blank page, and the layout jumps when real content lands. Each shape mirrors
/// the block rhythm of the dialect it fronts, so the wait reads as the page
/// arriving.
enum LoadingShape {
  /// Generic stack of text lines. The default, for screens with no strong
  /// structure of their own.
  list,

  /// Home's *briefing* dialect: dated masthead, the assurance hero, then a
  /// short queue of actions. Splits into two columns on an expanded window,
  /// matching what Home itself does at that width.
  briefing,

  /// The *dossier* dialect used by the read-only record screens: masthead,
  /// posture banner, instrument strip, then spec rows.
  dossier,

  /// The work-app rail embedded inside an already-loaded Home. A strip of
  /// tiles, no page chrome and no status line, since the page around it is
  /// already telling the reader where they are.
  rail,
}

/// Skeleton-style loading view. Prefer this over spinners for content loading.
///
/// Three things have to be true at once for a wait to read as a wait:
///
/// 1. **The placeholders are visible.** They are drawn in [AppColors.skeletonBase],
///    not in a border token. The border tokens put the bars at 1.47:1 against a
///    white scaffold, which is an empty screen.
/// 2. **The motion is visible.** A single highlight band sweeps left to right
///    across the whole skeleton as one continuous wavefront, sharing one shader
///    so the screen reads as a single surface developing rather than a set of
///    independently blinking bars. Slow and one directional on purpose: it
///    should say "working", not demand attention.
/// 3. **Something says so even when nothing moves.** A hairline progress track
///    sits above the skeleton. Under reduce-motion the track is replaced by the
///    loading label as plain text, so a device with animations switched off
///    still reports its status instead of showing a frozen grey page.
///
/// Reduce-motion is read from [MediaQuery.disableAnimations], the same signal
/// `Reveal` and the dossier meters use.
class AppLoadingView extends StatefulWidget {
  const AppLoadingView({
    super.key,
    this.lineCount = 5,
    this.shape = LoadingShape.list,
    this.semanticsLabel = 'Loading content',
    this.padding,
  });

  /// Number of lines drawn by [LoadingShape.list]. Ignored by the structural
  /// shapes, which have a fixed block rhythm.
  final int lineCount;

  final LoadingShape shape;

  /// Announced to screen readers, and shown as visible text when motion is
  /// switched off. Defaults to English; feature packages that have a
  /// [BuildContext] with localisations should pass the translated string, since
  /// the design system cannot depend on `cdot_l10n`.
  final String semanticsLabel;

  /// Overrides the page padding. Pass [EdgeInsets.zero] when embedding the
  /// skeleton inside a screen that has already applied its own gutter.
  final EdgeInsets? padding;

  @override
  State<AppLoadingView> createState() => _AppLoadingViewState();
}

class _AppLoadingViewState extends State<AppLoadingView>
    with SingleTickerProviderStateMixin {
  /// One full traverse of the sweep. Long enough to stay calm, short enough
  /// that a second pass starts before the wait feels stalled.
  static const Duration _sweepPeriod = Duration(milliseconds: 1600);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _sweepPeriod,
  );

  /// Whether the sweep is currently running. Kept in sync with the platform's
  /// reduce-motion setting in [didChangeDependencies] rather than latched once
  /// in `initState`, so toggling the setting takes effect without a restart.
  bool _sweeping = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduce && _sweeping) {
      _controller.stop();
      _sweeping = false;
    } else if (!reduce && !_sweeping) {
      // `repeat` without `reverse`: the band exits one edge and re-enters the
      // other. Reversing would read as a pulse and draw the eye back and forth.
      _controller.repeat();
      _sweeping = true;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final base = AppColors.skeletonBase(isDark: isDark);
    final highlight = AppColors.skeletonHighlight(isDark: isDark);

    final window = AppBreakpoints.of(context);
    final composition = _compositionFor(
      shape: widget.shape,
      window: window,
      lineCount: widget.lineCount,
      short: AppBreakpoints.isShort(context),
    );

    Widget masked(Widget child) => AnimatedBuilder(
          animation: _controller,
          builder: (_, inner) => ShaderMask(
            // Paints the gradient only where the blocks already are, leaving
            // the gaps between them untouched.
            blendMode: BlendMode.srcATop,
            shaderCallback: (rect) => _sweepShader(
              rect: rect,
              t: _sweeping ? _controller.value : null,
              base: base,
              highlight: highlight,
            ),
            child: inner,
          ),
          child: child,
        );

    // The rail sits inside a loaded page, so it gets the bars and the sweep and
    // none of the page furniture.
    if (widget.shape == LoadingShape.rail) {
      return Semantics(
        label: widget.semanticsLabel,
        liveRegion: true,
        child: masked(_Blocks(specs: composition.primary, color: base)),
      );
    }

    final gutter = AppBreakpoints.gutter(window);
    // Home carries no app bar, so its skeleton has to clear the status bar the
    // same way the real briefing does, or the masthead jumps down on arrival.
    final topInset = widget.shape == LoadingShape.briefing
        ? MediaQuery.paddingOf(context).top + AppSpacing.md
        : AppSpacing.lg;

    return Semantics(
      label: widget.semanticsLabel,
      liveRegion: true,
      // Scrollable so a `RefreshIndicator` wrapping the loading state still
      // responds to a pull. Otherwise the one gesture a stuck user reaches for
      // does nothing precisely while they are waiting.
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: widget.padding ??
            EdgeInsets.fromLTRB(gutter, topInset, gutter, AppSpacing.xxl),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: composition.maxWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _StatusLine(
                  sweep: _sweeping ? _controller : null,
                  label: widget.semanticsLabel,
                ),
                const SizedBox(height: AppSpacing.lg),
                masked(_Composed(composition: composition, color: base)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The one element that is not a placeholder: a hairline indeterminate track,
/// or the loading label when motion is off.
///
/// Brand colour is spent here and nowhere else in the loading state, because
/// this is the only part of the screen making a claim ("something is
/// happening") rather than standing in for content.
class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.sweep, required this.label});

  /// Drives the moving segment, or null when motion is suppressed.
  final Animation<double>? sweep;
  final String label;

  /// Fraction of the track the moving segment occupies.
  static const double _segment = 0.3;
  static const double _height = 3;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sweep = this.sweep;

    if (sweep == null) {
      return ExcludeSemantics(
        child: Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            letterSpacing: 0.2,
          ),
        ),
      );
    }

    return ExcludeSemantics(
      child: SizedBox(
        height: _height,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: theme.colorScheme.primary.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(_height),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(_height),
            child: AnimatedBuilder(
              animation: sweep,
              builder: (context, _) {
                // Travels edge to edge in step with the sweep above it, so the
                // two read as one movement rather than two competing ones.
                final position = -1 + 2 * sweep.value;
                return Align(
                  alignment: Alignment(position.clamp(-1.0, 1.0), 0),
                  child: FractionallySizedBox(
                    widthFactor: _segment,
                    // Without an explicit height factor the segment takes the
                    // smallest height the loose constraints allow, which is
                    // zero, and the track renders as an empty rule.
                    heightFactor: 1,
                    child: ColoredBox(color: theme.colorScheme.primary),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// The travelling highlight, as a shader spanning the whole skeleton.
///
/// One shader across every block is what makes the sweep read as a single
/// wavefront: a block near the right edge lights up later than one on the left,
/// exactly as a physical sheen would. Returns a flat [base] fill when [t] is
/// null (reduce-motion), so the skeleton keeps its shape without moving.
Shader _sweepShader({
  required Rect rect,
  required double? t,
  required Color base,
  required Color highlight,
}) {
  if (t == null) {
    return LinearGradient(colors: [base, base]).createShader(rect);
  }

  /// Half-width of the band, as a fraction of the sweep's travel.
  const band = 0.18;

  // Travel from fully off the leading edge to fully off the trailing one, so
  // the band never appears or vanishes mid-screen.
  final centre = -band + t * (1 + 2 * band);
  final stops = <double>[
    (centre - band).clamp(0.0, 1.0),
    centre.clamp(0.0, 1.0),
    (centre + band).clamp(0.0, 1.0),
  ];

  return LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [base, highlight, base],
    stops: stops,
  ).createShader(rect);
}

/// One skeleton block: a placeholder for a line, a card, or a strip cell.
@immutable
class _BlockSpec {
  const _BlockSpec({
    required this.height,
    this.widthFactor = 1,
    this.radius = AppRadii.smallAll,
    this.gap = AppSpacing.sm,
    this.columns = 1,
  });

  final double height;
  final double widthFactor;
  final BorderRadius radius;

  /// Space below this block.
  final double gap;

  /// When > 1, the block is drawn as that many equal cells in a row: the
  /// instrument strip, or the work-app rail.
  final int columns;
}

/// A shape's block groups at one window class.
///
/// [secondary] is empty for every single-column composition. When it is
/// populated the skeleton splits, mirroring the screen it fronts rather than
/// stretching one portrait column across a tablet.
@immutable
class _Composition {
  const _Composition({
    required this.primary,
    this.masthead = const [],
    this.secondary = const [],
    this.maxWidth = AppBreakpoints.maxContentWidth,
  });

  /// Full-width band above the split. Only used when [secondary] is populated.
  final List<_BlockSpec> masthead;
  final List<_BlockSpec> primary;
  final List<_BlockSpec> secondary;
  final double maxWidth;

  bool get isSplit => secondary.isNotEmpty;
}

class _Composed extends StatelessWidget {
  const _Composed({required this.composition, required this.color});

  final _Composition composition;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (!composition.isSplit) {
      return _Blocks(specs: composition.primary, color: color);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Blocks(specs: composition.masthead, color: color),
        const SizedBox(height: AppSpacing.xl),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: _Blocks(specs: composition.primary, color: color),
            ),
            const SizedBox(width: AppSpacing.xxl),
            Expanded(
              flex: 2,
              child: _Blocks(specs: composition.secondary, color: color),
            ),
          ],
        ),
      ],
    );
  }
}

class _Blocks extends StatelessWidget {
  const _Blocks({required this.specs, required this.color});

  final List<_BlockSpec> specs;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final spec in specs)
            Padding(
              padding: EdgeInsets.only(bottom: spec.gap),
              child: _Block(block: spec, color: color),
            ),
        ],
      );
}

class _Block extends StatelessWidget {
  const _Block({required this.block, required this.color});

  final _BlockSpec block;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (block.columns > 1) {
      return Row(
        children: [
          for (var i = 0; i < block.columns; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.sm),
            Expanded(child: _bar(context)),
          ],
        ],
      );
    }
    return FractionallySizedBox(
      widthFactor: block.widthFactor,
      alignment: AlignmentDirectional.centerStart,
      child: _bar(context),
    );
  }

  Widget _bar(BuildContext context) => Container(
        height: block.height,
        decoration: BoxDecoration(color: color, borderRadius: block.radius),
      );
}

/// Block rhythm per shape and window class. Heights are the placeholder's own
/// geometry rather than spacing, so they are literal here; every gap comes from
/// [AppSpacing].
_Composition _compositionFor({
  required LoadingShape shape,
  required AppWindowClass window,
  required int lineCount,
  required bool short,
}) {
  switch (shape) {
    case LoadingShape.list:
      return _Composition(
        primary: [
          for (var i = 0; i < lineCount; i++)
            _BlockSpec(
              height: 14,
              widthFactor: i.isEven ? 0.95 : 0.7,
              gap: i == lineCount - 1 ? 0 : AppSpacing.sm,
            ),
        ],
      );

    case LoadingShape.rail:
      // Three tiles across, matching the 132dp work-app cards. Equal columns
      // rather than the real rail's fixed widths, so the placeholder can never
      // overflow a narrow phone.
      return const _Composition(
        primary: [
          _BlockSpec(height: 132, columns: 3, radius: AppRadii.cardAll, gap: 0),
        ],
      );

    case LoadingShape.briefing:
      // A phone in landscape has no room for the full hero, and neither does
      // the real briefing.
      final hero = short ? 96.0 : 148.0;

      final mastheadBlocks = <_BlockSpec>[
        // Dated masthead: small date line over the greeting.
        const _BlockSpec(height: 12, widthFactor: 0.42, gap: AppSpacing.xs),
        const _BlockSpec(height: 26, widthFactor: 0.66, gap: AppSpacing.xxs),
        const _BlockSpec(height: 12, widthFactor: 0.5, gap: 0),
      ];
      List<_BlockSpec> heroAndQueue({required double trailingGap}) => [
            _BlockSpec(
              height: hero,
              radius: AppRadii.cardAll,
              gap: AppSpacing.xl,
            ),
            // "Needs you" rule, then the action queue.
            const _BlockSpec(height: 12, widthFactor: 0.3, gap: AppSpacing.md),
            const _BlockSpec(
              height: 64,
              radius: AppRadii.cardAll,
              gap: AppSpacing.sm,
            ),
            const _BlockSpec(
              height: 64,
              radius: AppRadii.cardAll,
              gap: AppSpacing.sm,
            ),
            _BlockSpec(
              height: 64,
              radius: AppRadii.cardAll,
              gap: trailingGap,
            ),
          ];

      // Shortcuts and the work-app rail. On a phone they carry on down the one
      // column; on a tablet they become the narrow second column. Without them
      // the skeleton stopped halfway down the fold and the rest of the screen
      // was, again, blank.
      const everyday = <_BlockSpec>[
        _BlockSpec(height: 12, widthFactor: 0.34, gap: AppSpacing.md),
        _BlockSpec(
          height: 92,
          columns: 2,
          radius: AppRadii.cardAll,
          gap: AppSpacing.sm,
        ),
        _BlockSpec(
          height: 92,
          columns: 2,
          radius: AppRadii.cardAll,
          gap: AppSpacing.xl,
        ),
        _BlockSpec(height: 12, widthFactor: 0.4, gap: AppSpacing.md),
        _BlockSpec(height: 132, columns: 3, radius: AppRadii.cardAll, gap: 0),
      ];

      // On a tablet the briefing splits: verdict and task queue in the wide
      // column, shortcuts and work apps beside it. The skeleton splits with it.
      if (window == AppWindowClass.expanded) {
        return _Composition(
          maxWidth: 1100,
          masthead: mastheadBlocks,
          primary: heroAndQueue(trailingGap: 0),
          secondary: everyday,
        );
      }

      return _Composition(
        primary: [
          ...mastheadBlocks.take(2),
          const _BlockSpec(height: 12, widthFactor: 0.5, gap: AppSpacing.xl),
          ...heroAndQueue(trailingGap: AppSpacing.xxl),
          ...everyday,
        ],
      );

    case LoadingShape.dossier:
      return const _Composition(
        primary: [
          // Typographic masthead.
          _BlockSpec(height: 12, widthFactor: 0.34, gap: AppSpacing.xs),
          _BlockSpec(height: 28, widthFactor: 0.72, gap: AppSpacing.xl),
          // PostureBanner.
          _BlockSpec(height: 76, radius: AppRadii.cardAll, gap: AppSpacing.xl),
          // MetricStrip, three instruments across.
          _BlockSpec(
            height: 56,
            columns: 3,
            radius: AppRadii.cardAll,
            gap: AppSpacing.xxl,
          ),
          // Numbered SectionRule, then a hairline SpecList.
          _BlockSpec(height: 12, widthFactor: 0.28, gap: AppSpacing.md),
          _BlockSpec(height: 14, widthFactor: 0.9, gap: AppSpacing.sm),
          _BlockSpec(height: 14, widthFactor: 0.75, gap: AppSpacing.sm),
          _BlockSpec(height: 14, widthFactor: 0.85, gap: AppSpacing.sm),
          _BlockSpec(height: 14, widthFactor: 0.6, gap: 0),
        ],
      );
  }
}
