import 'package:flutter/material.dart';

import 'app_button.dart';
import 'app_page_state.dart';
import '../tokens/app_icons.dart';

/// A screen that loaded successfully and has nothing to show.
///
/// Shares [AppPageState] with [AppErrorView] so an empty list and a failed one
/// are framed identically; only the wording, the icon and the weight of the
/// action differ. The tone stays neutral: nothing here is wrong.
class AppEmptyState extends StatelessWidget {
  const AppEmptyState({
    required this.title,
    required this.message,
    super.key,
    this.icon = AppIcons.inbox,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return AppPageState(
      icon: icon,
      title: title,
      message: message,
      actionLabel: actionLabel,
      onAction: onAction,
      // Secondary: an empty state's action is an offer, not the thing the
      // screen is asking for.
      actionVariant: AppButtonVariant.secondary,
    );
  }
}
