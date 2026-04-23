import 'package:flutter/material.dart';

import '../tokens/app_radii.dart';
import '../tokens/app_spacing.dart';

/// Skeleton-style loading view. Prefer this over spinners for content loading.
class AppLoadingView extends StatefulWidget {
  const AppLoadingView({super.key, this.lineCount = 5});

  final int lineCount;

  @override
  State<AppLoadingView> createState() => _AppLoadingViewState();
}

class _AppLoadingViewState extends State<AppLoadingView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void initState() {
    super.initState();
    // Respect reduce-motion: skip the shimmer loop, keep the static skeleton.
    if (!WidgetsBinding.instance.disableAnimations) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading content',
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: List<Widget>.generate(widget.lineCount, (index) {
            final double width = (index.isEven ? 0.95 : 0.7);
            return Padding(
              padding: EdgeInsets.only(
                bottom: index == widget.lineCount - 1 ? 0 : AppSpacing.sm,
              ),
              child: _Skeleton(
                controller: _controller,
                widthFactor: width,
              ),
            );
          }),
        ),
      ),
    );
  }
}

class _Skeleton extends StatelessWidget {
  const _Skeleton({required this.controller, required this.widthFactor});
  final AnimationController controller;
  final double widthFactor;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return AnimatedBuilder(
      animation: controller,
      builder: (_, __) {
        final double opacity = 0.4 + controller.value * 0.3;
        return FractionallySizedBox(
          widthFactor: widthFactor,
          alignment: Alignment.centerLeft,
          child: Container(
            height: 14,
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest
                  .withValues(alpha: opacity),
              borderRadius: AppRadii.smallAll,
            ),
          ),
        );
      },
    );
  }
}
