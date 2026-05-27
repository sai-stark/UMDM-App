import 'package:flutter/widgets.dart';

/// A premium, micro-animation wrapper that provides organic physical feedback.
///
/// When tapped, it smoothly shrinks the child down slightly (default `0.96x`),
/// and springs it back to standard scale on release. It adds an ultra-premium,
/// responsive, and tactile feel to buttons and cards.
///
/// Uses a passive [Listener] to prevent gesture arena hijacking, ensuring nested
/// [InkWell] splashes and button callbacks trigger flawlessly.
class SpringScaleTap extends StatefulWidget {
  const SpringScaleTap({
    required this.child,
    required this.onTap,
    super.key,
    this.scaleBound = 0.96,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double scaleBound;

  @override
  State<SpringScaleTap> createState() => _SpringScaleTapState();
}

class _SpringScaleTapState extends State<SpringScaleTap>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 90),
    );
    _scaleAnimation = Tween<double>(
      begin: 1.0,
      end: widget.scaleBound,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.onTap == null) return widget.child;
    return Listener(
      onPointerDown: (_) => _controller.forward(),
      onPointerUp: (_) => _controller.reverse(),
      onPointerCancel: (_) => _controller.reverse(),
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: ScaleTransition(
          scale: _scaleAnimation,
          child: widget.child,
        ),
      ),
    );
  }
}
