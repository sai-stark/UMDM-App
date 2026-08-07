import 'package:flutter/material.dart';

import 'app_safe_area.dart';

/// Standard page scaffold. Feature screens should use this instead of raw
/// [Scaffold] so we get consistent safe-area handling and keyboard dismiss.
class AppScaffold extends StatelessWidget {
  const AppScaffold({
    required this.body,
    super.key,
    this.appBar,
    this.header,
    this.bottomNavigationBar,
    this.floatingActionButton,
    this.resizeToAvoidBottomInset = true,
    this.backgroundColor,
    this.dismissKeyboardOnTap = true,
  });

  final Widget body;
  final PreferredSizeWidget? appBar;

  /// A persistent header that owns the top inset itself.
  ///
  /// Distinct from [appBar]: this is an ordinary widget, free to size itself
  /// and to paint its own background all the way up behind the status bar.
  /// When it is supplied, [AppSafeArea] stops claiming the top inset — the
  /// header is responsible for padding by `MediaQuery.padding.top` — and the
  /// body is handed a [MediaQuery] with that inset already removed, so a
  /// scroll view underneath cannot add it a second time.
  final Widget? header;

  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;
  final bool resizeToAvoidBottomInset;
  final Color? backgroundColor;
  final bool dismissKeyboardOnTap;

  @override
  Widget build(BuildContext context) {
    final Widget content = header == null
        ? AppSafeArea(child: body)
        : Column(
            children: [
              header!,
              Expanded(
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: true,
                  child: AppSafeArea(top: false, child: body),
                ),
              ),
            ],
          );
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
