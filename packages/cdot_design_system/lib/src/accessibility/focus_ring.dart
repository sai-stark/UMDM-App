import 'package:flutter/material.dart';

import '../tokens/app_colors.dart';

/// A 2dp focus outline rendered in the brand accent colour when its child is
/// keyboard-focused. Wrap any custom interactive widget that doesn't already
/// inherit Material's focus ring.
class FocusRing extends StatefulWidget {
  const FocusRing({
    required this.child,
    super.key,
    this.borderRadius = const BorderRadius.all(Radius.circular(8)),
    this.focusNode,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final FocusNode? focusNode;
  final EdgeInsets padding;

  @override
  State<FocusRing> createState() => _FocusRingState();
}

class _FocusRingState extends State<FocusRing> {
  late final FocusNode _node = widget.focusNode ?? FocusNode();
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _node.addListener(_onFocus);
  }

  void _onFocus() {
    if (_node.hasFocus != _focused) {
      setState(() => _focused = _node.hasFocus);
    }
  }

  @override
  void dispose() {
    _node.removeListener(_onFocus);
    if (widget.focusNode == null) {
      _node.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _node,
      child: Padding(
        padding: widget.padding,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: widget.borderRadius,
            border: Border.all(
              color:
                  _focused ? AppColors.focusRing : Colors.transparent,
              width: 2,
            ),
          ),
          child: widget.child,
        ),
      ),
    );
  }
}
