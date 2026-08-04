import 'dart:async';

import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';

/// What a screen shows while the console is still registering this device,
/// instead of the error view it used to show.
///
/// The first launch after enrollment reliably fails: the handoff has not
/// landed, or the console has accepted the device but has no record for it yet.
/// That state clears on its own, usually inside a minute, so presenting it as a
/// failure was both alarming and wrong. Nothing here asks the user to fix
/// anything, because there is nothing for them to fix.
///
/// It retries by itself, which is the point. A "pull to refresh in a moment"
/// message puts the burden on someone who has just been handed a work phone and
/// has no idea what a management console is. The view polls quietly instead,
/// and the manual action stays only for the person who would rather press
/// something than wait.
class SyncPendingView extends StatefulWidget {
  const SyncPendingView({required this.onRetry, super.key});

  /// Re-runs the data chain. The same callback the error view's Retry uses, so
  /// an automatic attempt and a manual one are the identical operation.
  final VoidCallback onRetry;

  /// Gap between the early attempts, while the sync is still within its normal
  /// window.
  static const Duration eagerInterval = Duration(seconds: 15);

  /// Gap after [eagerAttempts]. Slower because a sync that has not finished by
  /// now will not finish in the next fifteen seconds either, and this runs on a
  /// battery.
  static const Duration patientInterval = Duration(seconds: 30);

  /// Attempts made at [eagerInterval] before backing off. Four covers the first
  /// minute, which is what the copy promises.
  static const int eagerAttempts = 4;

  @override
  State<SyncPendingView> createState() => _SyncPendingViewState();
}

/// One clock for however many screens are waiting.
///
/// The tabs live in an indexed stack, so a user who looks around during the
/// first sync leaves Home, Apps and Device all mounted and all waiting on the
/// same chain. A timer per screen would triple the polling rate and let the
/// three of them disagree about how long the wait has been, which the copy is
/// counted from. They share one instead: one tick, one retry, one story.
class _FirstSyncPoll {
  _FirstSyncPoll._();

  static final Set<_SyncPendingViewState> _waiting = {};
  static Timer? _timer;

  /// Automatic attempts made since the first screen started waiting. Drives
  /// both the cadence and the switch to the slower copy.
  static int attempts = 0;

  static void join(_SyncPendingViewState view) {
    // First one in starts the wait. Later joiners inherit it rather than
    // resetting it, so opening a second tab does not rewind the clock.
    if (_waiting.isEmpty) attempts = 0;
    _waiting.add(view);
    if (_timer == null) _schedule();
  }

  static void leave(_SyncPendingViewState view) {
    _waiting.remove(view);
    if (_waiting.isEmpty) {
      _timer?.cancel();
      _timer = null;
      attempts = 0;
    }
  }

  /// One-shot rather than periodic so the interval can widen between attempts.
  static void _schedule() {
    _timer?.cancel();
    final interval = attempts < SyncPendingView.eagerAttempts
        ? SyncPendingView.eagerInterval
        : SyncPendingView.patientInterval;
    _timer = Timer(interval, _tick);
  }

  static void _tick() {
    if (_waiting.isEmpty) {
      _timer = null;
      return;
    }
    attempts++;
    // Every waiting screen retries the same providers, so one call refreshes
    // all of them.
    _waiting.first.widget.onRetry();
    for (final view in _waiting) {
      view.refresh();
    }
    _schedule();
  }

  /// A manual press restarts the clock so the next automatic attempt is not
  /// half a second behind it, and does not count towards the back-off: the user
  /// asking is not evidence that the sync is slow.
  static void manual(_SyncPendingViewState view) {
    view.widget.onRetry();
    _schedule();
  }
}

class _SyncPendingViewState extends State<SyncPendingView> {
  @override
  void initState() {
    super.initState();
    _FirstSyncPoll.join(this);
  }

  @override
  void dispose() {
    _FirstSyncPoll.leave(this);
    super.dispose();
  }

  /// Called by the shared clock after an attempt, so the copy can move on.
  void refresh() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final overdue = _FirstSyncPoll.attempts >= SyncPendingView.eagerAttempts;

    // Framed by the same page state as every error and empty screen, so the
    // waiting message lands where the user is already looking. Info, not
    // warning: nothing has gone wrong yet.
    return AppPageState(
      icon: Icons.sync_rounded,
      tone: AppStatusTone.info,
      title: overdue ? l10n.syncPendingSlowTitle : l10n.syncPendingTitle,
      message: overdue ? l10n.syncPendingSlowMessage : l10n.syncPendingMessage,
      actionLabel: l10n.actionCheckNow,
      // Secondary: the app is already doing this on its own, so the button is
      // an option, not the way out.
      actionVariant: AppButtonVariant.secondary,
      onAction: () => _FirstSyncPoll.manual(this),
    );
  }
}
