import 'dart:typed_data';

import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/installed_apps_providers.dart';

/// The real launcher icon for a package, read from the device's package
/// manager.
///
/// The console never sends artwork, so the only honest icon available is the
/// one the handset already has. When the package isn't installed here — a work
/// app queued for install, or a row on a platform with no package channel —
/// the tile falls back to a monogram tinted from the package name. That is a
/// placeholder, not a claim: it never borrows another app's identity.
///
/// Decorative by design. The row beside it already carries the app name, so the
/// tile is hidden from the semantics tree rather than read out twice.
class AppIcon extends ConsumerStatefulWidget {
  const AppIcon({
    required this.packageName,
    required this.label,
    super.key,
    this.size = 40,
  });

  final String? packageName;

  /// Used for the monogram and its tint when there is no icon to show.
  final String label;

  final double size;

  @override
  ConsumerState<AppIcon> createState() => _AppIconState();
}

class _AppIconState extends ConsumerState<AppIcon> {
  Uint8List? _bytes;

  /// False until the lookup has come back, so the fallback monogram doesn't
  /// flash in front of an icon that is about to arrive.
  bool _resolved = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(AppIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.packageName != widget.packageName) {
      _bytes = null;
      _resolved = false;
      _load();
    }
  }

  void _load() {
    final pkg = widget.packageName;
    if (pkg == null || pkg.isEmpty) {
      _resolved = true;
      return;
    }

    final service = ref.read(installedAppsServiceProvider);

    // Already fetched this session: paint on the first frame, no fade, no
    // second trip to the platform.
    if (service.isResolved(pkg)) {
      _bytes = service.cachedIcon(pkg);
      _resolved = true;
      return;
    }

    service.icon(pkg).then((bytes) {
      if (!mounted || widget.packageName != pkg) return;
      setState(() {
        _bytes = bytes;
        _resolved = true;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _bytes;
    final Widget child;
    if (bytes != null) {
      child = ClipRRect(
        borderRadius: AppRadii.mediumAll,
        child: Image.memory(
          bytes,
          width: widget.size,
          height: widget.size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) =>
              _Monogram(label: widget.label, size: widget.size),
        ),
      );
    } else if (_resolved) {
      child = _Monogram(label: widget.label, size: widget.size);
    } else {
      child = _Pending(size: widget.size);
    }

    final bool reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    return ExcludeSemantics(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedSwitcher(
          duration:
              reduceMotion ? Duration.zero : const Duration(milliseconds: 180),
          child: KeyedSubtree(
            key: ValueKey(bytes != null ? 'icon' : (_resolved ? 'mono' : 'wait')),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Quiet placeholder held while the platform is being asked. Deliberately
/// featureless: an empty tile reads as "loading", a monogram would read as an
/// answer.
class _Pending extends StatelessWidget {
  const _Pending({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: AppRadii.mediumAll,
      ),
    );
  }
}

/// First letter on a tint derived from the app name — stable per app, muted
/// enough to sit in a list of real icons without competing with them.
class _Monogram extends StatelessWidget {
  const _Monogram({required this.label, required this.size});

  final String label;
  final double size;

  /// Hue anchors picked from the palette's own family so a wall of fallbacks
  /// still reads as this product, not as a random colour wheel.
  static const _tints = <Color>[
    AppColors.brandPrimary,
    AppColors.info,
    AppColors.success,
    AppColors.warning,
    Color(0xFF8B5CF6), // violet
    Color(0xFF0EA5E9), // sky
    Color(0xFF14B8A6), // teal
    Color(0xFFEC4899), // rose
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final trimmed = label.trim();
    final initial = trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase();

    // Deterministic: the same app keeps the same tile across launches.
    var hash = 0;
    for (final unit in trimmed.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    final tint = _tints[hash % _tints.length];

    // The glyph carries the contrast, not the fill: a light wash behind a dark
    // letter clears 4.5:1 in both themes, which a saturated tile would not.
    final fill = isDark
        ? Color.alphaBlend(tint.withValues(alpha: 0.22), theme.colorScheme.surface)
        : Color.alphaBlend(tint.withValues(alpha: 0.12), Colors.white);
    final ink = isDark
        ? Color.alphaBlend(tint.withValues(alpha: 0.65), Colors.white)
        : Color.alphaBlend(Colors.black.withValues(alpha: 0.35), tint);

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: AppRadii.mediumAll,
        border: Border.all(color: tint.withValues(alpha: isDark ? 0.35 : 0.20)),
      ),
      child: Text(
        initial,
        style: theme.textTheme.titleMedium?.copyWith(
          color: ink,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.42,
          height: 1,
        ),
      ),
    );
  }
}
