import 'package:flutter/material.dart';

import 'app_page_state.dart';
import 'app_status_chip.dart';
import '../tokens/app_icons.dart';

/// A screen that could not load what it was asked for.
///
/// Geometry comes from [AppPageState], so this sits in exactly the same place
/// on Home as it does on the record screens. What this adds is the meaning: a
/// default [tone] of danger, which callers are expected to soften when the
/// failure is not the device's fault. `ErrorPresentation` in the feature layer
/// picks the tone and icon per exception kind, so an offline screen reads as a
/// statement of fact and a broken enrollment reads as a problem.
class AppErrorView extends StatelessWidget {
  const AppErrorView({
    required this.title,
    required this.message,
    super.key,
    this.onRetry,
    this.retryLabel = 'Retry',
    this.tone = AppStatusTone.danger,
    this.icon = AppIcons.error,
  });

  final String title;
  final String message;
  final VoidCallback? onRetry;
  final String retryLabel;
  final AppStatusTone tone;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return AppPageState(
      icon: icon,
      title: title,
      message: message,
      tone: tone,
      actionLabel: onRetry == null ? null : retryLabel,
      onAction: onRetry,
    );
  }
}
