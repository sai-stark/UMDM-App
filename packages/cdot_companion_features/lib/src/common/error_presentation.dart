import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';

import '../device/services/connectivity_service.dart';
import '../device/services/uemb_api_client.dart';
import 'widgets/sync_pending_view.dart';

/// The two strings an [AppErrorView] needs, resolved from whatever a provider
/// threw.
///
/// Screens used to compose these by hand — `DeviceIdentityException.titleFor`
/// for the headline and `error.toString()` for the body. That works only while
/// every exception's `toString` is already a sentence fit to show a user, which
/// stopped being true once network faults needed localised copy. Doing it in
/// one place also means a new error kind gets its wording once, not six times.
class ErrorPresentation {
  const ErrorPresentation(
    this.title,
    this.message, {
    this.tone = AppStatusTone.danger,
    this.icon = Icons.error_outline_rounded,
  });

  /// Headline — what went wrong.
  final String title;

  /// Body — what the user can do about it.
  final String message;

  /// How loudly to say it.
  ///
  /// Only a failure the device cannot recover from on its own earns
  /// [AppStatusTone.danger]. Being offline is a fact about the room, not a
  /// fault, and a red alarm for it is the app crying wolf on the one screen
  /// where the user most needs to trust it.
  final AppStatusTone tone;

  /// Paired with [tone] so state is never carried by colour alone.
  final IconData icon;

  /// Resolves [error] into copy. [fallbackTitle] is the screen's own
  /// "could not load X" headline, used whenever the error does not carry a
  /// better one of its own.
  static ErrorPresentation of(
    AppLocalizations l10n,
    Object error,
    String fallbackTitle,
  ) {
    // A network fault is the one failure the user can actually fix, so it gets
    // the most specific wording: connect, or wait and retry.
    if (error is NetworkUnavailableException) {
      return switch (error.kind) {
        NetworkFailureKind.offline => ErrorPresentation(
            l10n.errorOfflineTitle,
            l10n.errorOfflineMessage,
            tone: AppStatusTone.neutral,
            icon: Icons.cloud_off_rounded,
          ),
        NetworkFailureKind.timedOut => ErrorPresentation(
            l10n.errorTimeoutTitle,
            l10n.errorTimeoutMessage,
            // Transient and worth retrying, but the connection did exist, so
            // this is a caution rather than a breakage.
            tone: AppStatusTone.warning,
            icon: Icons.schedule_rounded,
          ),
      };
    }

    // Carries its own headline, and a message already written for the user.
    // An unresolved identity is genuinely broken: it needs IT, not a retry.
    if (error is DeviceIdentityException) {
      return ErrorPresentation(
        error.title,
        error.message,
        icon: Icons.badge_outlined,
      );
    }

    return ErrorPresentation(fallbackTitle, error.toString());
  }

  /// True when [error] is the console still catching up rather than anything
  /// being wrong, so the screen should wait it out instead of reporting a
  /// failure. See [DeviceIdentityException.pending].
  static bool isPendingSync(Object error) =>
      error is DeviceIdentityException && error.pending;

  /// The view every data screen shows when its provider fails: resolved copy
  /// plus a retry. Built here so the six `AsyncValue.error` branches stay one
  /// line each and cannot drift apart.
  ///
  /// A first sync that has not landed yet is not routed through the error copy
  /// at all. It gets [SyncPendingView], which says so calmly and keeps retrying
  /// on its own until the console answers.
  static Widget view(
    AppLocalizations l10n,
    Object error, {
    required String fallbackTitle,
    required VoidCallback onRetry,
  }) {
    if (isPendingSync(error)) {
      return SyncPendingView(onRetry: onRetry);
    }

    final copy = of(l10n, error, fallbackTitle);
    return AppErrorView(
      title: copy.title,
      message: copy.message,
      tone: copy.tone,
      icon: copy.icon,
      retryLabel: l10n.actionRetry,
      onRetry: onRetry,
    );
  }
}
