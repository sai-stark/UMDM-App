import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';

import '../../common/widgets/dossier.dart';

/// Presentation language for **Home only**.
///
/// The Device hub speaks the *dossier* dialect — a spec-sheet report of what
/// the device is. Home speaks a **briefing** dialect: what the reader should do
/// about it today. Deliberately different shapes, so the two tabs never read as
/// the same screen twice:
///
///   • [BriefingMasthead] — dated, time-aware greeting + data freshness, where
///     the dossier has an eyebrow + spec subtitle.
///   • [AssuranceHero] — a tinted, count-led verdict with two distinct
///     compositions, where the dossier has the rail-and-badge `PostureBanner`.
///   • [ActionQueue] — numbered tasks framed as work to do, where the dossier
///     has icon-tiled `DossierNavRow`s and definition lists.
///   • [ShortcutGrid] — compact adaptive tiles, where the dossier has stacked
///     full-width rows.
///
/// All of it is theme-aware and adapts across [AppWindowClass]es.

const List<FontFeature> _tabular = [FontFeature.tabularFigures()];

// ── Masthead ─────────────────────────────────────────────────────────────────

/// The compact bar that takes over once [BriefingMasthead] has scrolled away.
///
/// Home's masthead lives *inside* the scroll view, which is right — the
/// greeting is content, not chrome, and pinning it would waste a fifth of a
/// phone screen on every scroll. But the screen had nothing above it either,
/// so scrolling ran the hero straight under the system clock with no surface
/// between them and no reminder of which tab you were on.
///
/// This is the answer: nothing at all at rest, then a hairline-ruled bar
/// carrying the screen name and its freshness, faded in over the last stretch
/// of the masthead's travel. It repeats the masthead rather than inventing new
/// facts, which is allowed precisely because the two are never on screen at
/// once.
class BriefingStickyBar extends StatelessWidget {
  const BriefingStickyBar({
    required this.title,
    required this.progress,
    super.key,
    this.freshness,
    this.stale = false,
  });

  /// Screen name, shown once the masthead's greeting is gone.
  final String title;

  /// 0 while the masthead is fully visible, 1 once it has cleared. Values in
  /// between drive the fade so the bar arrives with the scroll rather than
  /// snapping in.
  final double progress;

  final String? freshness;
  final bool stale;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final double t = progress.clamp(0.0, 1.0);
    final double top = MediaQuery.of(context).padding.top;

    return IgnorePointer(
      ignoring: t < 0.5,
      child: Opacity(
        opacity: t,
        child: Container(
          padding: EdgeInsets.fromLTRB(
            AppBreakpoints.gutter(AppBreakpoints.of(context)),
            top + AppSpacing.xs,
            AppBreakpoints.gutter(AppBreakpoints.of(context)),
            AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            border: Border(
              bottom: BorderSide(color: theme.colorScheme.outlineVariant),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge,
                ),
              ),
              if (freshness != null) ...[
                const SizedBox(width: AppSpacing.sm),
                Text(
                  freshness!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: stale
                        ? AppColors.warningInk(
                            isDark: theme.brightness == Brightness.dark,
                          )
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Dated greeting + the one thing the dossier never says: how fresh this data
/// actually is. On a short window (phone landscape) the greeting drops a step
/// in size so the hero below still lands above the fold.
class BriefingMasthead extends StatelessWidget {
  const BriefingMasthead({
    required this.date,
    required this.greeting,
    required this.deviceLine,
    super.key,
    this.freshness,
    this.stale = false,
  });

  /// Formatted date line, e.g. `MONDAY · 27 JULY`.
  final String date;

  /// Time-aware greeting, e.g. `Good morning`.
  final String greeting;

  /// Quiet supporting line naming the device this briefing is about.
  final String deviceLine;

  /// Relative last-sync label, e.g. `4 min ago`. Omitted while unknown.
  final String? freshness;

  /// Whether [freshness] is old enough that the reader should not trust it.
  final bool stale;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final short = AppBreakpoints.isShort(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          date.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.6,
            fontSize: 11,
            fontFeatures: _tabular,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          greeting,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: (short
                  ? theme.textTheme.headlineSmall
                  : theme.textTheme.headlineLarge)
              ?.copyWith(
            fontWeight: FontWeight.w800,
            height: 1.02,
            letterSpacing: -0.8,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        _MetaLine(
          deviceLine: deviceLine,
          freshness: freshness,
          stale: stale,
        ),
      ],
    );
  }
}

/// `Pixel 7 · synced 4 min ago` — wraps instead of truncating when a long
/// device name meets a long relative time on a narrow screen.
class _MetaLine extends StatelessWidget {
  const _MetaLine({
    required this.deviceLine,
    required this.freshness,
    required this.stale,
  });

  final String deviceLine;
  final String? freshness;
  final bool stale;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quiet = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.xs,
      runSpacing: 2,
      children: [
        Text(deviceLine, style: quiet),
        if (freshness != null)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 5,
                height: 5,
                margin: const EdgeInsets.only(right: 6),
                decoration: BoxDecoration(
                  color: stale ? AppColors.warning : AppColors.success,
                  shape: BoxShape.circle,
                ),
              ),
              Text(
                freshness!,
                style: quiet?.copyWith(
                  fontFeatures: _tabular,
                  color: stale
                      ? AppColors.warning
                      : theme.colorScheme.onSurfaceVariant,
                  fontWeight: stale ? FontWeight.w600 : null,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

// ── Assurance hero ───────────────────────────────────────────────────────────

/// The verdict, framed as *what this means for you* rather than as a policy
/// reading. Two deliberately different compositions:
///
///   • **clear** — a glyph, a calm headline, and a hairline footer of
///     reassurance ("protected since …").
///   • **attention** — an oversized tabular count against a hairline rule, no
///     footer, so the eye lands on the number and the tap target below it.
class AssuranceHero extends StatelessWidget {
  const AssuranceHero({
    required this.tone,
    required this.title,
    required this.detail,
    super.key,
    this.count,
    this.footerLabel,
    this.footerValue,
    this.onTap,
  });

  final DossierTone tone;
  final String title;
  final String detail;

  /// Number of things demanding attention. Null (or 0) renders the calm state.
  final int? count;

  final String? footerLabel;
  final String? footerValue;
  final VoidCallback? onTap;

  bool get _attention => (count ?? 0) > 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = dossierPalette(context, tone);

    return SpringScaleTap(
      onTap: onTap,
      scaleBound: 0.99,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: p.tint,
          borderRadius: AppRadii.modalAll,
          border: Border.all(color: p.fg.withValues(alpha: 0.22)),
        ),
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_attention)
              _AttentionHead(
                count: count!,
                tone: tone,
                title: title,
                detail: detail,
                onTap: onTap,
              )
            else
              _ClearHead(
                tone: tone,
                title: title,
                detail: detail,
                onTap: onTap,
              ),
            if (!_attention && footerValue != null && footerLabel != null) ...[
              const SizedBox(height: AppSpacing.md),
              Divider(height: 1, color: p.fg.withValues(alpha: 0.22)),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      footerLabel!.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                        fontSize: 10.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    footerValue!,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontFeatures: _tabular,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ClearHead extends StatelessWidget {
  const _ClearHead({
    required this.tone,
    required this.title,
    required this.detail,
    required this.onTap,
  });

  final DossierTone tone;
  final String title;
  final String detail;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = dossierPalette(context, tone);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(AppIcons.verified, size: 30, color: p.fg),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                detail,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        if (onTap != null)
          Icon(
            AppIcons.chevronRight,
            color: theme.colorScheme.onSurfaceVariant,
          ),
      ],
    );
  }
}

class _AttentionHead extends StatelessWidget {
  const _AttentionHead({
    required this.count,
    required this.tone,
    required this.title,
    required this.detail,
    required this.onTap,
  });

  final int count;
  final DossierTone tone;
  final String title;
  final String detail;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = dossierPalette(context, tone);

    return IntrinsicHeight(
      child: Row(
        children: [
          Text(
            count.toString(),
            style: theme.textTheme.displaySmall?.copyWith(
              color: p.fg,
              fontWeight: FontWeight.w800,
              height: 0.95,
              letterSpacing: -2,
              fontFeatures: _tabular,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          VerticalDivider(
            width: 1,
            thickness: 1,
            color: p.fg.withValues(alpha: 0.28),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  detail,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          if (onTap != null)
            Icon(
              AppIcons.chevronRight,
              color: theme.colorScheme.onSurfaceVariant,
            ),
        ],
      ),
    );
  }
}

// ── Action queue ─────────────────────────────────────────────────────────────

/// One thing the reader can act on, in their words — not the backend's.
class BriefingAction {
  const BriefingAction({
    required this.title,
    required this.detail,
    this.tone = DossierTone.warning,
    this.onTap,
  });

  final String title;
  final String detail;
  final DossierTone tone;
  final VoidCallback? onTap;
}

/// Numbered task rows. The index carries the tone colour instead of an icon
/// tile, so the queue reads as an ordered list of work rather than as another
/// menu of destinations.
class ActionQueue extends StatelessWidget {
  const ActionQueue({required this.actions, super.key});

  final List<BriefingAction> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: AppRadii.cardAll,
        border: Border.all(
          color: theme.colorScheme.outline.withValues(alpha: 0.18),
        ),
      ),
      child: Column(
        children: [
          for (int i = 0; i < actions.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                indent: AppSpacing.md + 26 + AppSpacing.sm,
                color: theme.colorScheme.outline.withValues(alpha: 0.12),
              ),
            _ActionRow(index: i + 1, action: actions[i]),
          ],
        ],
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({required this.index, required this.action});

  final int index;
  final BriefingAction action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = dossierPalette(context, action.tone);

    return Semantics(
      button: action.onTap != null,
      label: action.title,
      child: SpringScaleTap(
        onTap: action.onTap,
        scaleBound: 0.985,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget + 8,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: SizedBox(
                    width: 26,
                    child: Text(
                      index.toString().padLeft(2, '0'),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: p.fg,
                        fontWeight: FontWeight.w800,
                        fontFeatures: _tabular,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        action.title,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        action.detail,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
                if (action.onTap != null) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Icon(
                    AppIcons.chevronRight,
                    size: 20,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Shortcut tiles ───────────────────────────────────────────────────────────

class BriefingShortcut {
  const BriefingShortcut({
    required this.icon,
    required this.label,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
}

/// Compact square-ish tiles: two across on a phone, four across once the window
/// is wide enough that a two-column grid would leave a dead half-screen.
class ShortcutGrid extends StatelessWidget {
  const ShortcutGrid({required this.shortcuts, super.key});

  final List<BriefingShortcut> shortcuts;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns =
            AppBreakpoints.classOf(constraints.maxWidth) == AppWindowClass.compact
                ? 2
                : 4;
        const gap = AppSpacing.sm;
        final width =
            (constraints.maxWidth - gap * (columns - 1)) / columns;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final shortcut in shortcuts)
              SizedBox(width: width, child: _ShortcutTile(shortcut: shortcut)),
          ],
        );
      },
    );
  }
}

class _ShortcutTile extends StatelessWidget {
  const _ShortcutTile({required this.shortcut});

  final BriefingShortcut shortcut;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Semantics(
      button: true,
      label: shortcut.label,
      child: SpringScaleTap(
        onTap: shortcut.onTap,
        scaleBound: 0.97,
        child: Padding(
          // Unboxed — sits directly on the page rather than as its own card.
          // Home already stacks the hero, Needs You group and Work Apps as
          // bordered blocks; a fourth repeats "identical card grid" and
          // dilutes all of them equally instead of letting one lead.
          //
          // A rule across the top of each tile gives the grid its structure
          // instead, the way a printed index divides its columns. What used to
          // be here was a 32dp tinted chip holding a 17dp glyph — an icon too
          // small to read inside a box too small to matter, with the label
          // pushed to the far edge of a 92dp `spaceBetween` column so the two
          // never looked related.
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(height: 1, color: theme.colorScheme.outlineVariant),
              const SizedBox(height: AppSpacing.sm + 2),
              // No tint. A shortcut is navigation, not a state, so it carries
              // no semantic tone — the old brand/info/neutral mix put three
              // different colours on four tiles for no reason a reader could
              // name.
              Icon(
                shortcut.icon,
                size: 22,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                shortcut.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
