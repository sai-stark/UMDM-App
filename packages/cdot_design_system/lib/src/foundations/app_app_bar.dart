import 'package:flutter/material.dart';

import '../accessibility/minimum_touch_target.dart';
import '../tokens/app_spacing.dart';

/// Standard app bar used by every screen with top chrome.
///
/// Enforces a single title style (from [TextTheme.titleLarge]) and always
/// sizes interactive icons to 48x48 dp via [MinimumTouchTarget].
class AppAppBar extends StatelessWidget implements PreferredSizeWidget {
  const AppAppBar({
    required this.title,
    super.key,
    this.leading,
    this.actions = const [],
    this.centerTitle = false,
    this.bottom,
  });

  final String title;
  final Widget? leading;
  final List<Widget> actions;
  final bool centerTitle;
  final PreferredSizeWidget? bottom;

  @override
  Size get preferredSize =>
      Size.fromHeight(kToolbarHeight + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: Text(title),
      leading: leading,
      centerTitle: centerTitle,
      actions: [
        for (final Widget action in actions)
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.xxs),
            child: MinimumTouchTarget(child: action),
          ),
      ],
      bottom: bottom,
    );
  }
}
