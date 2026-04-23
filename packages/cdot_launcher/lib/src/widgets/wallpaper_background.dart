import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';

/// Subtle two-tone wallpaper for the launcher. Intentionally non-photographic
/// to avoid the trendy bokeh aesthetic; this is a calm institutional look.
class WallpaperBackground extends StatelessWidget {
  const WallpaperBackground({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const [AppColors.surfaceDark, AppColors.surfaceDarkAlt]
              : const [AppColors.surfaceLight, AppColors.surfaceLightAlt],
        ),
      ),
      child: child,
    );
  }
}
