import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

/// Blocks the app until background location is granted "all the time".
///
/// A managed device is normally granted `ACCESS_BACKGROUND_LOCATION` by the DPC
/// with `setPermissionGrantState`, and this gate never appears. It exists for
/// the cases the policy does not cover — a manually enrolled device, a policy
/// that has not landed yet, or a user who turned the permission back off in
/// Settings — because without it the foreground service runs, holds its
/// notification, and reports `locationStatus: denied` forever.
///
/// The user is told what is being collected and why before being sent to the
/// system dialog. That disclosure is the point: silently inheriting an
/// auto-granted permission is exactly what a location-tracking app must not do.
///
/// Android 11+ will not grant "Allow all the time" from an in-app dialog — the
/// first request can only reach "While using the app", and the upgrade has to
/// be made on the app's settings page. [permission_handler] routes that for us;
/// the gate re-checks on resume so returning from Settings clears it.
class BackgroundLocationGate extends StatefulWidget {
  const BackgroundLocationGate({required this.child, super.key});

  final Widget child;

  @override
  State<BackgroundLocationGate> createState() => _BackgroundLocationGateState();
}

enum _GateState { checking, blocked, permanentlyDenied, servicesOff, granted }

class _BackgroundLocationGateState extends State<BackgroundLocationGate>
    with WidgetsBindingObserver {
  _GateState _state = _GateState.checking;
  bool _requesting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _evaluate();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back from the system settings page is the only way the upgrade to
    // "Allow all the time" can happen, and it produces no callback of its own.
    if (state == AppLifecycleState.resumed) _evaluate();
  }

  Future<void> _evaluate() async {
    final servicesOn = await Geolocator.isLocationServiceEnabled();
    if (!servicesOn) {
      _set(_GateState.servicesOff);
      return;
    }

    final always = await Permission.locationAlways.status;
    if (always.isGranted) {
      _set(_GateState.granted);
      return;
    }
    _set(
      always.isPermanentlyDenied
          ? _GateState.permanentlyDenied
          : _GateState.blocked,
    );
  }

  void _set(_GateState next) {
    if (!mounted || _state == next) return;
    setState(() => _state = next);
  }

  Future<void> _request() async {
    setState(() => _requesting = true);
    try {
      // Foreground location has to be held before "all the time" can even be
      // asked for; requesting the background one first is refused outright.
      final whileInUse = await Permission.locationWhenInUse.request();
      if (whileInUse.isGranted) {
        await Permission.locationAlways.request();
      }

      // Android 13+. Not a gate: the service runs either way, but without this
      // the mandatory ongoing notification is suppressed and tracking would be
      // invisible to the person being tracked.
      if (await Permission.notification.isDenied) {
        await Permission.notification.request();
      }

      await _evaluate();
    } finally {
      if (mounted) setState(() => _requesting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    switch (_state) {
      case _GateState.granted:
        return widget.child;
      case _GateState.checking:
        return const AppScaffold(body: AppLoadingView());
      case _GateState.blocked:
      case _GateState.permanentlyDenied:
      case _GateState.servicesOff:
        return _GateScreen(
          state: _state,
          busy: _requesting,
          onRequest: _request,
          onOpenSettings: openAppSettings,
          onOpenLocationSettings: Geolocator.openLocationSettings,
        );
    }
  }
}

class _GateScreen extends StatelessWidget {
  const _GateScreen({
    required this.state,
    required this.busy,
    required this.onRequest,
    required this.onOpenSettings,
    required this.onOpenLocationSettings,
  });

  final _GateState state;
  final bool busy;
  final Future<void> Function() onRequest;
  final Future<bool> Function() onOpenSettings;
  final Future<void> Function() onOpenLocationSettings;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    final String title;
    final String body;
    final String action;
    final Future<void> Function() onPressed;

    switch (state) {
      case _GateState.servicesOff:
        title = l10n.bgLocationServicesOffTitle;
        body = l10n.bgLocationServicesOffBody;
        action = l10n.bgLocationOpenLocationSettings;
        onPressed = onOpenLocationSettings;
      case _GateState.permanentlyDenied:
        title = l10n.bgLocationRequiredTitle;
        body = l10n.bgLocationPermanentlyDeniedBody;
        action = l10n.bgLocationOpenAppSettings;
        onPressed = onOpenSettings;
      case _GateState.blocked:
      case _GateState.granted:
      case _GateState.checking:
        title = l10n.bgLocationRequiredTitle;
        body = l10n.bgLocationRequiredBody;
        action = l10n.bgLocationGrantAction;
        onPressed = onRequest;
    }

    return AppScaffold(
      // No app bar and no back affordance: this is a requirement of being
      // enrolled, not a step the reader can decline and carry on past.
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top-anchored, matching the enrollment flow's icon+heading
              // vocabulary — not dead-centered in the middle of the screen.
              const SizedBox(height: AppSpacing.lg),
              Icon(
                Icons.my_location_outlined,
                size: 48,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                title,
                style: theme.textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                body,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),

              const Spacer(),

              // Bottom-anchored in the thumb zone, matching every other
              // primary action in the enrollment flow.
              AppButton(
                label: action,
                loading: busy,
                expand: true,
                onPressed: busy ? null : () => onPressed(),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                l10n.bgLocationWhyFooter,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
