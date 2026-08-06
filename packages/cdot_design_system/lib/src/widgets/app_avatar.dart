import 'package:flutter/material.dart';

import '../tokens/app_colors.dart';

enum AppAvatarSize {
  small(32),
  medium(40),
  large(56),
  xLarge(72);

  const AppAvatarSize(this.diameter);
  final double diameter;
}

class AppAvatar extends StatelessWidget {
  const AppAvatar({
    required this.initials,
    super.key,
    this.imageUrl,
    this.size = AppAvatarSize.medium,
    this.backgroundColor,
  });

  final String initials;
  final String? imageUrl;
  final AppAvatarSize size;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final double diameter = size.diameter;
    // Fill and initials travel as a pair so a caller-supplied fill still gets
    // legible initials, and the default inverts with the theme.
    final Color bg = backgroundColor ?? theme.colorScheme.primary;
    final Color ink = backgroundColor == null
        ? theme.colorScheme.onPrimary
        : ThemeData.estimateBrightnessForColor(bg) == Brightness.dark
            ? AppColors.textPrimaryDark
            : AppColors.textPrimaryLight;
    return Semantics(
      label: 'Avatar for $initials',
      child: Container(
        width: diameter,
        height: diameter,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
          image: imageUrl != null
              ? DecorationImage(
                  image: NetworkImage(imageUrl!),
                  fit: BoxFit.cover,
                )
              : null,
        ),
        alignment: Alignment.center,
        child: imageUrl != null
            ? null
            : Text(
                initials,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: ink,
                  fontSize: diameter * 0.4,
                ),
              ),
      ),
    );
  }
}
