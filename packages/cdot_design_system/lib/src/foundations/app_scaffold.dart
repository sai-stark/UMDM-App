import 'package:flutter/material.dart';

import 'app_safe_area.dart';

/// Standard page scaffold. Feature screens should use this instead of raw
/// [Scaffold] so we get consistent safe-area handling and keyboard dismiss.
class AppScaffold extends StatelessWidget {
  const AppScaffold({
    required this.body,
    super.key,
    this.appBar,
    this.bottomNavigationBar,
    this.floatingActionButton,
    this.resizeToAvoidBottomInset = true,
    this.backgroundColor,
    this.dismissKeyboardOnTap = true,
  });

  final Widget body;
  final PreferredSizeWidget? appBar;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;
  final bool resizeToAvoidBottomInset;
  final Color? backgroundColor;
  final bool dismissKeyboardOnTap;

  @override
  Widget build(BuildContext context) {
    final Widget content = AppSafeArea(child: body);
    return Scaffold(
      appBar: appBar,
      bottomNavigationBar: bottomNavigationBar,
      floatingActionButton: floatingActionButton,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      backgroundColor: backgroundColor,
      body: dismissKeyboardOnTap
          ? GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
              child: content,
            )
          : content,
    );
  }
}
