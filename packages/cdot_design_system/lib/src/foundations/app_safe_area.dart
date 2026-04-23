import 'package:flutter/widgets.dart';

/// Thin wrapper around [SafeArea] that defaults to ignoring the bottom inset
/// when a persistent bottom bar is already present (the bottom bar handles it).
class AppSafeArea extends StatelessWidget {
  const AppSafeArea({
    required this.child,
    super.key,
    this.top = true,
    this.bottom = true,
    this.left = true,
    this.right = true,
  });

  final Widget child;
  final bool top;
  final bool bottom;
  final bool left;
  final bool right;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: top,
      bottom: bottom,
      left: left,
      right: right,
      child: child,
    );
  }
}
