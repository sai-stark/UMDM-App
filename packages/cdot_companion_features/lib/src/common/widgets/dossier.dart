import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';

/// Shared presentation language for the device *dossier* screens — the Device
/// Summary and the Management Profile are two reports that speak one editorial
/// spec-sheet dialect:
///
///   • a typographic [DossierMasthead] (no gradient-hero template),
///   • a [PostureBanner] that elevates the single fact that matters,
///   • a [MetricStrip] instrument cluster for live readings,
///   • numbered, hairline-ruled [SectionRule] + [SpecList] sections that break
///     the "endless identical rows" monotony.
///
/// Everything is theme-aware (light + dark) and reuses the design-system
/// tokens, so the reports still read as one product with the rest of the app.

const List<FontFeature> _tabular = [FontFeature.tabularFigures()];

/// Semantic accents used across the dossier. Kept separate from
/// [AppStatusTone] so these widgets can resolve their own tinted surfaces.
enum DossierTone { brand, success, warning, danger, info, neutral }

class _Palette {
  const _Palette(this.fg, this.tint);
  final Color fg;
  final Color tint;
}

/// Foreground colour + tinted surface for [tone], so screens outside this file
/// (e.g. the Home briefing) can speak the same semantic-colour dialect.
({Color fg, Color tint}) dossierPalette(
    BuildContext context, DossierTone tone) {
  final p = _palette(context, tone);
  return (fg: p.fg, tint: p.tint);
}

_Palette _palette(BuildContext context, DossierTone tone) {
  final theme = Theme.of(context);
  final bool dark = theme.brightness == Brightness.dark;
  switch (tone) {
    case DossierTone.brand:
      return _Palette(
        AppColors.brandPrimary,
        AppColors.brandPrimary.withValues(alpha: dark ? 0.18 : 0.09),
      );
    case DossierTone.success:
      return _Palette(
        AppColors.success,
        dark ? AppColors.successSurfaceDark : AppColors.successSurface,
      );
    case DossierTone.warning:
      return _Palette(
        AppColors.warning,
        dark ? AppColors.warningSurfaceDark : AppColors.warningSurface,
      );
    case DossierTone.danger:
      return _Palette(
        AppColors.danger,
        dark ? AppColors.dangerSurfaceDark : AppColors.dangerSurface,
      );
    case DossierTone.info:
      return _Palette(
        AppColors.info,
        dark ? AppColors.infoSurfaceDark : AppColors.infoSurface,
      );
    case DossierTone.neutral:
      return _Palette(
        theme.colorScheme.onSurfaceVariant,
        theme.colorScheme.surfaceContainerHighest,
      );
  }
}

/// Title-cases a backend token for display. Handles `SCREAMING_SNAKE` (the
/// Android Management API's enum values, e.g. `COMPANY_OWNED`) and
/// `lowerCamelCase` (its JSON field names, e.g. `autoDateAndTimeZone`) alike —
/// both appear as raw strings in the same API responses.
String prettyToken(String raw) => raw
    // Split camelCase boundaries into separate words before the snake-case
    // split below, so "autoDateAndTimeZone" reaches it as "auto Date And Time
    // Zone" rather than one unbroken run.
    .replaceAllMapped(
      RegExp(r'([a-z0-9])([A-Z])'),
      (m) => '${m[1]} ${m[2]}',
    )
    .replaceAllMapped(
      RegExp(r'([A-Z]+)([A-Z][a-z])'),
      (m) => '${m[1]} ${m[2]}',
    )
    .split(RegExp(r'[_\s]+'))
    .where((w) => w.isNotEmpty)
    .map((w) => w[0].toUpperCase() + w.substring(1).toLowerCase())
    .join(' ');

// ── Masthead ─────────────────────────────────────────────────────────────────

/// Editorial report header: an eyebrow with a live status dot, a heavy display
/// title, and a quiet spec subtitle. Sits on the page — deliberately not a card.
class DossierMasthead extends StatelessWidget {
  const DossierMasthead({
    required this.eyebrow,
    required this.title,
    super.key,
    this.subtitle,
    this.statusTone = DossierTone.neutral,
  });

  final String eyebrow;
  final String title;
  final String? subtitle;
  final DossierTone statusTone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dot = _palette(context, statusTone).fg;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 7,
              height: 7,
              margin: const EdgeInsets.only(right: AppSpacing.xs),
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            Flexible(
              child: Text(
                eyebrow.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.6,
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          title,
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
            height: 1.05,
            letterSpacing: -0.5,
          ),
        ),
        if (subtitle != null && subtitle!.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            subtitle!,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontFeatures: _tabular,
            ),
          ),
        ],
      ],
    );
  }
}

// ── Posture banner ───────────────────────────────────────────────────────────

/// The one thing the reader should see first — device is secure & compliant, or
/// N issues need attention. A tone-coloured leading rail + icon badge carry the
/// signal; the copy stays on a neutral surface so it's readable in both themes.
class PostureBanner extends StatelessWidget {
  const PostureBanner({
    required this.tone,
    required this.icon,
    required this.title,
    super.key,
    this.detail,
    this.trailing,
  });

  final DossierTone tone;
  final IconData icon;
  final String title;
  final String? detail;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = _palette(context, tone);

    return ClipRRect(
      borderRadius: AppRadii.modalAll,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: AppRadii.modalAll,
          border: Border.all(
            color: theme.colorScheme.outline.withValues(alpha: 0.18),
          ),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 4, color: p.fg),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: p.tint,
                          borderRadius: AppRadii.mediumAll,
                        ),
                        child: Icon(icon, color: p.fg, size: 21),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (detail != null && detail!.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                detail!,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (trailing != null) ...[
                        const SizedBox(width: AppSpacing.sm),
                        trailing!,
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Metric strip (instrument cluster) ────────────────────────────────────────

class DossierMetric {
  const DossierMetric({
    required this.icon,
    required this.label,
    required this.value,
    this.fraction,
    this.tone = DossierTone.brand,
    this.caption,
  });

  final IconData icon;
  final String label;
  final String value;
  final double? fraction;
  final DossierTone tone;
  final String? caption;
}

/// A single card holding N readouts divided by hairlines — reads as one
/// instrument panel rather than a row of identical cards.
class MetricStrip extends StatelessWidget {
  const MetricStrip({required this.metrics, super.key});

  final List<DossierMetric> metrics;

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
      child: ClipRRect(
        borderRadius: AppRadii.cardAll,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (int i = 0; i < metrics.length; i++) ...[
                if (i > 0)
                  VerticalDivider(
                    width: 1,
                    thickness: 1,
                    color: theme.colorScheme.outline.withValues(alpha: 0.14),
                  ),
                Expanded(child: _Readout(metric: metrics[i])),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Readout extends StatelessWidget {
  const _Readout({required this.metric});
  final DossierMetric metric;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = _palette(context, metric.tone);
    final bool dark = theme.brightness == Brightness.dark;

    return ColoredBox(
      color: p.fg.withValues(alpha: dark ? 0.14 : 0.05),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(metric.icon, size: 15, color: p.fg),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    metric.label.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      fontSize: 10,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              metric.value,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                fontFeatures: _tabular,
                letterSpacing: -0.5,
              ),
            ),
            if (metric.caption != null) ...[
              const SizedBox(height: 1),
              Text(
                metric.caption!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontSize: 10,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            _MeterBar(fraction: metric.fraction, color: p.fg),
          ],
        ),
      ),
    );
  }
}

/// A meter that fills from empty to [fraction] once on entry — the strip's
/// signature motion — or renders instantly under reduce-motion. Indeterminate
/// when [fraction] is null.
class _MeterBar extends StatelessWidget {
  const _MeterBar({required this.fraction, required this.color});
  final double? fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bg = theme.colorScheme.surfaceContainerHighest;
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    Widget bar(double? value) => ClipRRect(
          borderRadius: AppRadii.smallAll,
          child: LinearProgressIndicator(
            minHeight: 5,
            value: value,
            backgroundColor: bg,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        );

    if (fraction == null) return bar(null);
    if (reduce) return bar(fraction);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: fraction),
      duration: const Duration(milliseconds: 720),
      curve: Curves.easeOutCubic,
      builder: (_, value, __) => bar(value),
    );
  }
}

// ── Numbered section rule ────────────────────────────────────────────────────

/// `01 · IDENTITY ─────────────` — an editorial section marker that gives each
/// block its own presence instead of one flat wall of rows.
class SectionRule extends StatelessWidget {
  const SectionRule({
    required this.label,
    super.key,
    this.index,
    this.trailing,
  });

  /// Optional editorial section number (`01`). Omit for a plain rule.
  final int? index;
  final String label;

  /// Optional action shown at the right end of the rule (e.g. a "See all"
  /// text button).
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        if (index != null) ...[
          Text(
            index!.toString().padLeft(2, '0'),
            style: theme.textTheme.labelMedium?.copyWith(
              color: AppColors.brandPrimary,
              fontWeight: FontWeight.w800,
              fontFeatures: _tabular,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
        Text(
          label.toUpperCase(),
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.onSurface,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Divider(
            color: theme.colorScheme.outline.withValues(alpha: 0.28),
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: AppSpacing.xs),
          trailing!,
        ],
      ],
    );
  }
}

// ── Definition-list spec rows ────────────────────────────────────────────────

class Spec {
  const Spec(
    this.label,
    this.value, {
    this.mono = false,
    this.valueColor,
    this.hint,
  });

  final String label;
  final String value;
  final bool mono;
  final Color? valueColor;

  /// A short plain-language line shown under the value, for MDM/Android
  /// Enterprise terms ("Profile Owner", policy enum names) a non-technical
  /// reader wouldn't otherwise be able to place. Omit for self-explanatory
  /// specs — most of them don't need this.
  final String? hint;
}

/// A definition list — fixed-width label column, confident value, hairline
/// separators, no surrounding card. Far more scannable than icon rows.
class SpecList extends StatelessWidget {
  const SpecList({required this.items, super.key});

  final List<Spec> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        for (int i = 0; i < items.length; i++) ...[
          if (i > 0)
            Divider(
              height: 1,
              color: theme.colorScheme.outline.withValues(alpha: 0.12),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm + 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 116,
                  child: Text(
                    items[i].label.toUpperCase(),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      letterSpacing: 0.6,
                      fontSize: 10.5,
                      height: 1.4,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        items[i].value,
                        style: (items[i].mono
                                ? theme.textTheme.bodyMedium?.copyWith(
                                    fontFamily: 'monospace',
                                    letterSpacing: 0.2,
                                  )
                                : theme.textTheme.bodyLarge)
                            ?.copyWith(
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                          color:
                              items[i].valueColor ?? theme.colorScheme.onSurface,
                        ),
                      ),
                      if (items[i].hint != null) ...[
                        const SizedBox(height: 1),
                        Text(
                          items[i].hint!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

// ── Small status tag ─────────────────────────────────────────────────────────

class DossierTag extends StatelessWidget {
  const DossierTag({
    required this.label,
    required this.tone,
    super.key,
    this.icon,
  });

  final String label;
  final DossierTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = _palette(context, tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: p.tint,
        borderRadius: AppRadii.smallAll,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: p.fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: p.fg,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Navigable option row + group ─────────────────────────────────────────────

/// A refined, thumb-sized navigable option — a tinted icon tile, title,
/// optional subtitle, and a trailing chevron (or custom [trailing], e.g. a
/// [DossierTag] or a `Switch`). The single row type for every list-of-options
/// surface in the app, replacing the older bespoke `_NavRow` variants.
class DossierNavRow extends StatelessWidget {
  const DossierNavRow({
    required this.icon,
    required this.title,
    super.key,
    this.subtitle,
    this.onTap,
    this.tone = DossierTone.brand,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final DossierTone tone;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = _palette(context, tone);
    return Semantics(
      // Several rows in this family state a value and go nowhere (Server URL,
      // Last synced). Announcing those as buttons promises a destination that
      // isn't there.
      button: onTap != null,
      label: title,
      child: SpringScaleTap(
        onTap: onTap,
        scaleBound: 0.985,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: p.tint,
                    borderRadius: AppRadii.mediumAll,
                  ),
                  child: Icon(icon, size: 19, color: p.fg),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (subtitle != null && subtitle!.isNotEmpty) ...[
                        const SizedBox(height: 1),
                        Text(
                          subtitle!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                trailing ??
                    Icon(
                      AppIcons.chevronRight,
                      size: 20,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Rounded, hairline-divided container for a set of rows (typically
/// [DossierNavRow]s). Replaces the app's older `_InfoGroup` / `_SettingsGroup`.
class DossierGroup extends StatelessWidget {
  const DossierGroup({required this.children, super.key, this.dividerIndent});

  final List<Widget> children;

  /// Left inset of the inter-row hairline. Defaults to align under a
  /// [DossierNavRow]'s title (past its 38px icon tile).
  final double? dividerIndent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final indent = dividerIndent ?? (AppSpacing.md + 38 + AppSpacing.sm);
    return ClipRRect(
      borderRadius: AppRadii.cardAll,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: AppRadii.cardAll,
          border: Border.all(
            color: theme.colorScheme.outline.withValues(alpha: 0.18),
          ),
        ),
        child: Column(
          children: [
            for (int i = 0; i < children.length; i++) ...[
              children[i],
              if (i < children.length - 1)
                Divider(
                  height: 1,
                  indent: indent,
                  color: theme.colorScheme.outline.withValues(alpha: 0.12),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Staggered entrance ───────────────────────────────────────────────────────

/// Fades + lifts its child in once, after [delay]. One orchestrated page-load
/// reveal reads as more considered than scattered micro-interactions. Honors
/// the platform "reduce motion" setting.
class Reveal extends StatefulWidget {
  const Reveal({required this.child, super.key, this.delay = Duration.zero});

  final Widget child;
  final Duration delay;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> {
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(widget.delay, () {
      if (mounted) setState(() => _shown = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final bool visible = reduce || _shown;
    return AnimatedSlide(
      offset: visible ? Offset.zero : const Offset(0, 0.04),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
