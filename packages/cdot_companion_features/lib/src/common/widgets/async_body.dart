import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../error_presentation.dart';
import 'sync_pending_view.dart';

/// The three states every console-backed screen has: a skeleton, a resolved
/// failure, and the record itself.
///
/// Each screen used to spell out the same `when` by hand. That was survivable
/// while the branches were one line each, and stopped being once the first
/// sync earned a state of its own, which cannot be expressed as a `when`
/// branch at all: a pending sync has to outrank the loading skeleton, and
/// `when` has no way to say that.
///
/// Why it has to outrank it: [retryDeviceData] invalidates the root of the
/// chain, so a leaf rebuilds through `ref.watch`. Riverpod calls that a
/// *reload*, and `when` shows `loading` for reloads by default. Left alone,
/// every automatic retry replaced the waiting message with a skeleton for the
/// length of a round trip and then put it back, roughly every fifteen seconds,
/// which reads as a screen that cannot make up its mind. Worse, it remounted
/// [SyncPendingView] each time, resetting the attempt count that its back-off
/// and its "taking longer than usual" copy are both counted from, so the poll
/// never slowed down and the copy never changed.
///
/// Reading the retained error off the [AsyncValue] instead of taking a `when`
/// branch keeps the same view mounted across the whole wait, however many
/// attempts it takes.
class AsyncBody<T> extends StatelessWidget {
  const AsyncBody({
    required this.value,
    required this.fallbackTitle,
    required this.onRetry,
    required this.builder,
    super.key,
    this.shape = LoadingShape.dossier,
  });

  final AsyncValue<T> value;

  /// The screen's own "could not load X" headline, used when the error carries
  /// no better one of its own.
  final String fallbackTitle;

  /// Re-runs the console chain. Wired to the retry button, and to the automatic
  /// attempts [SyncPendingView] makes while a first sync is still landing.
  final VoidCallback onRetry;

  final Widget Function(T data) builder;

  /// Which skeleton stands in while the first load runs.
  final LoadingShape shape;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    // Checked before the loading branch, and on the retained error rather than
    // on a settled state, so the wait is uninterrupted while a retry is in
    // flight.
    final error = value.error;
    if (error != null && ErrorPresentation.isPendingSync(error)) {
      return SyncPendingView(onRetry: onRetry);
    }

    return value.when(
      loading: () => AppLoadingView(
        shape: shape,
        semanticsLabel: l10n.commonLoading,
      ),
      error: (e, _) => ErrorPresentation.view(
        l10n,
        e,
        fallbackTitle: fallbackTitle,
        onRetry: onRetry,
      ),
      data: builder,
    );
  }
}
