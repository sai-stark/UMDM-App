import 'package:cdot_core/cdot_core.dart';
import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:talker_flutter/talker_flutter.dart';

import '../controller/launcher_controller.dart';
import '../state/launcher_providers.dart';
import '../state/logger_provider.dart';
import '../state/managed_config_provider.dart';
import '../state/sso_session_provider.dart';

import '../screens/sso_auth_screen.dart';
import '../widgets/app_grid.dart';
import '../widgets/launcher_bottom_bar.dart';
import '../widgets/launcher_status_bar.dart';
import '../widgets/wallpaper_background.dart';

class LauncherHomeScreen extends ConsumerStatefulWidget {
  const LauncherHomeScreen({
    super.key,
    this.onSupport,
    this.onDeviceInfo,
    this.onExit,
  });

  final VoidCallback? onSupport;
  final VoidCallback? onDeviceInfo;
  final VoidCallback? onExit;

  @override
  ConsumerState<LauncherHomeScreen> createState() => _LauncherHomeScreenState();
}

class _LauncherHomeScreenState extends ConsumerState<LauncherHomeScreen>
    with WidgetsBindingObserver {
  // Auto-prompt the user to set us as the default Home exactly once per
  // process. If they decline, don't keep nagging — the persistent banner
  // already gives them a way back in.
  bool _autoPromptedDefaultHome = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // User may have just returned from the system "Default Home" picker;
      // re-query so the banner clears (or stays) accordingly.
      ref.read(launcherControllerProvider).refreshDefaultHome();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Eagerly initialize talker so it starts capturing logs immediately
    ref.watch(talkerProvider);

    final state = ref.watch(launcherStateProvider);
    // Swallow the system Back gesture — there's nowhere for the launcher to
    // pop to. This does NOT stop the Home or Recent-apps buttons; suppressing
    // those requires lock-task mode (see README § Android launcher behavior).
    return PopScope(
      canPop: false,
      child: AppScaffold(
        body: WallpaperBackground(
          child: state.when(
            data: (s) {
              _maybeAutoPromptDefaultHome(s);
              return Column(
                children: [
                  LauncherStatusBar(
                    organizationName: s.organizationName ?? 'Organization',
                    deviceLabel: s.deviceLabel ?? 'Managed device',
                  ),
                  if (s.isDefaultHome == false)
                    _DefaultHomeBanner(
                      onSet: () => ref
                          .read(launcherControllerProvider)
                          .requestDefaultHome(),
                    ),
                  Expanded(
                    child: AppGrid(
                      apps: s.apps,
                      onLaunch: (a) =>
                          _launchWithSso(context, ref, a),
                    ),
                  ),
                  LauncherBottomBar(
                    onSupport: widget.onSupport,
                    onDeviceInfo: widget.onDeviceInfo,
                    onEnterKiosk: () => _confirmEnterKiosk(context, ref),
                    onExit: widget.onExit,
                    isKioskActive: s.isKiosk,
                    onDebug: kDebugMode
                        ? () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => TalkerScreen(
                                  talker: ref.read(talkerProvider),
                                ),
                              ),
                            )
                        : null,
                  ),
                ],
              );
            },
            loading: () => const AppLoadingView(),
            error: (e, _) => AppErrorView(
              title: 'Couldn\'t load launcher',
              message: e.toString(),
              onRetry: () => ref.invalidate(launcherStateProvider),
            ),
          ),
        ),
      ),
    );
  }

  void _maybeAutoPromptDefaultHome(LauncherState s) {
    if (_autoPromptedDefaultHome) return;
    if (s.isDefaultHome != false) return;
    _autoPromptedDefaultHome = true;
    // Defer to the next frame — calling requestDefaultHome from inside build
    // would launch a system dialog while we're still painting.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(launcherControllerProvider).requestDefaultHome();
    });
  }

  Future<void> _launchWithSso(
    BuildContext context,
    WidgetRef ref,
    ManagedApp app,
  ) async {
    final ssoNotifier = ref.read(ssoSessionProvider.notifier);
    final controller = ref.read(launcherControllerProvider);
    final config = ref.read(managedConfigProvider);

    // ── Check if SSO is disabled or app is not in scope ──
    if (!config.shouldGateApp(app.packageName)) {
      controller.launchApp(app.packageName);
      return;
    }

    // Check both Flutter in-memory session AND native SharedPreferences.
    // The native overlay writes to SharedPreferences when the user
    // re-authenticates through the session-expiry dialog.
    bool sessionValid = ssoNotifier.isAuthenticated;
    if (!sessionValid) {
      sessionValid = await controller.isSsoSessionValid();
      if (sessionValid) {
        // Sync the native session back into Flutter state.
        ssoNotifier.login(
          username: 'mdm',
          duration: config.sessionDuration,
        );
      }
    }

    if (sessionValid) {
      controller.launchApp(app.packageName);
      return;
    }

    // Otherwise, push the SSO authentication screen.
    final SsoAuthResult? result = await Navigator.of(context).push<SsoAuthResult>(
      MaterialPageRoute<SsoAuthResult>(
        builder: (_) => SsoAuthScreen(
          targetApp: app,
          organizationName: config.organizationName,
        ),
      ),
    );

    if (!context.mounted) return;

    // If the user successfully authenticated, save the session to both
    // Flutter state AND native SharedPreferences, then launch the app.
    if (result != null) {
      if (result.authMethod == SsoAuthMethod.oidc) {
        ssoNotifier.loginOidc(
          username: result.username,
          accessToken: result.accessToken ?? '',
          idToken: result.idToken,
          refreshToken: result.refreshToken,
          tokenExpiry: result.tokenExpiry,
          duration: config.sessionDuration,
        );
      } else {
        ssoNotifier.login(
          username: result.username,
          duration: config.sessionDuration,
        );
      }
      await controller.setSsoSession();
      controller.launchApp(app.packageName);
    }
    // If result is null the user cancelled — do nothing.
  }

  Future<void> _confirmEnterKiosk(BuildContext context, WidgetRef ref) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Enter kiosk mode?'),
        content: const Text(
          'Pinning to this launcher hides the Recent-apps button and stops '
          'other apps from taking over Home. Android will show a one-time '
          'confirmation on most phones. To leave, use Admin exit.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Enter kiosk'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    final bool ok = await ref.read(launcherControllerProvider).enterKiosk();
    if (!context.mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not enter kiosk mode. On this device, enable '
            'Settings → Security → App pinning and try again.',
          ),
        ),
      );
    }
  }
}

class _DefaultHomeBanner extends StatelessWidget {
  const _DefaultHomeBanner({required this.onSet});

  final VoidCallback onSet;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(
          children: [
            Icon(
              Icons.warning_amber_rounded,
              color: theme.colorScheme.onErrorContainer,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'CDOT Launcher isn\'t your default Home app. Press Home and '
                'you\'ll go to the system launcher instead.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onErrorContainer,
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: onSet,
              child: const Text('Set default'),
            ),
          ],
        ),
      ),
    );
  }
}
