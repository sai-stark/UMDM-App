import 'package:flutter/material.dart';

import '../tokens/app_spacing.dart';

/// Guarantees its child occupies at least 48x48 dp of hit area by padding it
/// out. Use this around small icon buttons where the icon itself is <48dp.
class MinimumTouchTarget extends StatelessWidget {
  const MinimumTouchTarget({
    required this.child,
    super.key,
    this.size = AppSpacing.minTouchTarget,
  });

  final Widget child;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(minWidth: size, minHeight: size),
      child: Center(child: child),
    );
  }
}
