import 'dart:io' show Platform;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../tokens/app_spacing.dart';
import 'app_button.dart';

class AppDialogAction {
  const AppDialogAction({
    required this.label,
    required this.onPressed,
    this.isPrimary = false,
    this.isDestructive = false,
  });

  final String label;
  final VoidCallback onPressed;
  final bool isPrimary;
  final bool isDestructive;
}

/// Platform-adaptive dialog. Pass up to 2 actions (Cancel + Confirm style).
class AppDialog extends StatelessWidget {
  const AppDialog({
    required this.title,
    required this.body,
    super.key,
    this.actions = const [],
  });

  final String title;
  final String body;
  final List<AppDialogAction> actions;

  static Future<T?> show<T>(
    BuildContext context, {
    required String title,
    required String body,
    List<AppDialogAction> actions = const [],
  }) {
    final Widget dialog =
        AppDialog(title: title, body: body, actions: actions);
    if (!kIsWeb && Platform.isIOS) {
      return showCupertinoDialog<T>(
        context: context,
        builder: (_) => dialog,
      );
    }
    return showDialog<T>(
      context: context,
      builder: (_) => dialog,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb && Platform.isIOS) {
      return CupertinoAlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          for (final a in actions)
            CupertinoDialogAction(
              onPressed: a.onPressed,
              isDefaultAction: a.isPrimary,
              isDestructiveAction: a.isDestructive,
              child: Text(a.label),
            ),
        ],
      );
    }

    return AlertDialog(
      title: Text(title),
      content: Text(body),
      actionsPadding: const EdgeInsets.all(AppSpacing.md),
      actions: [
        for (final a in actions)
          AppButton(
            label: a.label,
            onPressed: a.onPressed,
            variant: a.isDestructive
                ? AppButtonVariant.destructive
                : (a.isPrimary
                    ? AppButtonVariant.primary
                    : AppButtonVariant.tertiary),
            size: AppButtonSize.small,
          ),
      ],
    );
  }
}
