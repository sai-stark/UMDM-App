import 'package:cdot_companion_features/cdot_companion_features.dart';
import 'package:cdot_core/cdot_core.dart';
import 'package:cdot_launcher/cdot_launcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/app_providers.dart';
import '../shell/main_shell_screen.dart';

/// Provides the singleton [GoRouter] for the app.
///
/// The redirect logic sends unenrolled users into `/enroll`, enrolled users
/// in kiosk mode straight into `/launcher`, and everyone else to `/home`.
final appRouterProvider = Provider<GoRouter>((ref) {
  // The router must be built exactly once: `ref` is captured by every route
  // builder and navigation callback below, and Riverpod invalidates a captured
  // `ref` as soon as one of this provider's dependencies changes. So instead of
  // `ref.watch`, we subscribe with `ref.listen` and push changes into GoRouter
  // through `refreshListenable`, reading the live values inside `redirect`.
  final refresh = _RouterRefresh();
  ref.onDispose(refresh.dispose);

  ref.listen<bool>(enrollmentCompleteProvider, (_, __) => refresh.notify());
  ref.listen<DeviceMode>(kioskModeProvider, (_, __) => refresh.notify());
  ref.listen<AsyncValue<EnrollmentCheckResult>>(
    silentEnrollmentCheckProvider,
    (_, next) {
      // A device provisioned by IT (work profile / managed config) is
      // implicitly enrolled even before any manual flow. Mirror that into the
      // shared enrollment flag so the rest of the app (agent handshake,
      // telemetry sync) activates. Deferred via microtask: Riverpod forbids
      // mutating another provider while this one is building.
      if (next.valueOrNull == EnrollmentCheckResult.silentEnrollment) {
        Future.microtask(() {
          if (!ref.read(enrollmentCompleteProvider)) {
            debugPrint(
              '[Router] Silent enrollment detected — bypassing login screen.',
            );
            ref.read(enrollmentCompleteProvider.notifier).state = true;
          }
        });
      }
      refresh.notify();
    },
    fireImmediately: true,
  );

  return GoRouter(
    initialLocation: RouteNames.splash,
    debugLogDiagnostics: false,
    navigatorKey: _rootNavigatorKey,
    refreshListenable: refresh,
    redirect: (context, state) {
      final String loc = state.matchedLocation;
      final isEnrollRoute = loc.startsWith('/enroll');

      final silentCheck = ref.read(silentEnrollmentCheckProvider);
      final kioskMode = ref.read(kioskModeProvider);
      final enrolled = ref.read(enrollmentCompleteProvider) ||
          silentCheck.valueOrNull == EnrollmentCheckResult.silentEnrollment;

      // While the silent enrollment check is still loading, stay on splash.
      if (silentCheck.isLoading) {
        return loc == RouteNames.splash ? null : RouteNames.splash;
      }

      if (!enrolled) {
        return isEnrollRoute ? null : RouteNames.enrollMethod;
      }

      // If enrolled but currently visiting enrollment pages, redirect to dashboard or kiosk launcher
      if (isEnrollRoute || loc == RouteNames.splash) {
        if (kioskMode != DeviceMode.agent) return RouteNames.launcher;
        return RouteNames.home;
      }

      return null;
    },
    routes: [
      // Enrollment
      GoRoute(
        path: RouteNames.enrollMethod,
        builder: (context, _) => EnrollMethodScreen(
          onMethodChosen: (type) {
            // Both methods feed the real Android Device Policy handoff: QR
            // opens the live scanner; URL opens a text-entry screen. Neither
            // reaches the dashboard — only the OS can create the work profile.
            if (type == EnrollmentType.qrCode) {
              context.go(RouteNames.enrollScan);
            } else {
              context.go(RouteNames.enrollUrl);
            }
          },
          // Debug builds only (the screen hides this in release): flip the
          // enrollment flag so the redirect drops straight into the dashboard.
          onSkip: () {
            ref.read(enrollmentCompleteProvider.notifier).state = true;
            // Kick the handshake off here rather than leaving it to the
            // conditional `ref.watch` in CdotMdmApp. Skipping enrollment must
            // still produce a real handoff — it is what resolves the deviceId
            // the dashboard screens are keyed on.
            debugPrint('[Router] Enrollment skipped (debug) — starting agent handshake.');
            ref.read(agentHandshakeProvider);
            context.go(RouteNames.home);
          },
        ),
      ),
      GoRoute(
        path: RouteNames.enrollUrl,
        builder: (context, _) => EnrollUrlScreen(
          onSubmit: (details) {
            ref.read(enrollmentPayloadProvider.notifier).state = details;
            // Same handoff as a scanned QR code.
            context.go(RouteNames.enrollHandoff);
          },
          onCancel: () => context.go(RouteNames.enrollMethod),
        ),
      ),
      GoRoute(
        path: RouteNames.enrollScan,
        builder: (context, _) => QrScanScreen(
          onScanned: (payload) {
            ref.read(enrollmentPayloadProvider.notifier).state = payload;
            // Stored raw: the QR may be a provisioning bundle, an enrollment
            // link or a bare token, and the handoff decides which route the
            // platform can take from it. An app can't enroll the device itself.
            context.go(RouteNames.enrollHandoff);
          },
          onCancel: () => context.go(RouteNames.enrollMethod),
        ),
      ),
      GoRoute(
        path: RouteNames.enrollHandoff,
        builder: (context, _) => EnrollHandoffScreen(
          payload: ref.read(enrollmentPayloadProvider) ?? '',
          onCancel: () => context.go(RouteNames.enrollMethod),
        ),
      ),

      // Main tab shell
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            MainShellScreen(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.home,
                builder: (context, _) => HomeScreen(
                  onSeeAllApps: () => context.go(RouteNames.apps),
                  onComplianceTap: () =>
                      context.push(RouteNames.deviceCompliance),
                  onOpenDevice: () => context.push(RouteNames.deviceSummary),
                  onOpenPolicy: () => context.push(RouteNames.deviceProfile),
                  onOpenLocation: () => context.push('/device/info/tracking'),
                  onReportIssue: () => context.go(RouteNames.support),
                ),
                routes: [
                  GoRoute(
                    path: 'info',
                    redirect: (_, __) => RouteNames.deviceInfo,
                  ),
                ],
              ),
              GoRoute(
                path: RouteNames.deviceCompliance,
                builder: (context, _) => const ComplianceScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.apps,
                builder: (context, _) => AppCatalogScreen(
                  onOpenApp: (id) => context.push(RouteNames.appDetailFor(id)),
                ),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (_, state) => AppDetailScreen(
                      id: state.pathParameters['id']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.messages,
                builder: (context, _) => MessagesListScreen(
                  onOpen: (id) => context.push(RouteNames.messageDetailFor(id)),
                ),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (_, state) => MessageDetailScreen(
                      id: state.pathParameters['id']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          // Device Info tab
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.deviceInfo,
                builder: (_, __) => const DeviceInfoScreen(),
                routes: [
                  GoRoute(
                    path: 'summary',
                    builder: (_, __) => const DeviceSummaryScreen(),
                  ),
                  GoRoute(
                    path: 'profile',
                    builder: (_, __) => const ProfileDetailScreen(),
                  ),
                  GoRoute(
                    path: 'tracking',
                    builder: (_, __) => const LocationDetailsScreen(),
                  ),
                  GoRoute(
                    path: 'debug-config',
                    builder: (_, __) => const DebugConfigScreen(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.settings,
                builder: (context, _) => SettingsScreen(
                  onAboutTap: () => context.push(RouteNames.about),
                  onSecurityDebugTap: kSecurityDebugAvailable
                      ? () => context.push(RouteNames.securityDebug)
                      : null,
                  onNetworkLogsTap: () =>
                      context.push(RouteNames.networkLogs),
                  onAccountTap: () => context.push(RouteNames.account),
                  onSignOut: () {
                    // Stops the foreground service and clears the durable
                    // enrollment flag. Without this the service would keep
                    // reporting a signed-out device's location, and would
                    // restart itself on the next boot.
                    BackgroundTrackingService.markUnenrolled();
                    ref.read(enrollmentCompleteProvider.notifier).state = false;
                    context.go(RouteNames.enrollMethod);
                  },
                ),
                routes: [
                  GoRoute(
                    path: 'account',
                    builder: (_, __) => const AccountDetailScreen(),
                  ),
                  GoRoute(
                    path: 'about',
                    builder: (_, __) => const AboutScreen(),
                  ),
                  GoRoute(
                    path: 'security-debug',
                    builder: (_, __) => const SecurityDebugScreen(),
                  ),
                  GoRoute(
                    path: 'network-logs',
                    builder: (_, __) => const NetworkLogScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),

      // Launcher (rooted at a new navigator so the back gesture doesn't
      // escape the kiosk).
      GoRoute(
        path: RouteNames.launcher,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, _) => LauncherHomeScreen(
          onSupport: () => context.push(RouteNames.support),
          onDeviceInfo: () => context.push(RouteNames.deviceInfo),
          onExit: () => context.push(RouteNames.launcherExit),
        ),
      ),
      GoRoute(
        path: RouteNames.launcherExit,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, _) => ExitPasscodeScreen(
          onSuccess: () {
            ref.read(kioskModeProvider.notifier).state = DeviceMode.agent;
            context.go(RouteNames.home);
          },
          onCancel: () => context.pop(),
        ),
      ),
    ],
  );
});

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();

/// Bridges Riverpod state changes into GoRouter's `refreshListenable` so the
/// router can re-evaluate `redirect` without the provider itself rebuilding.
class _RouterRefresh extends ChangeNotifier {
  void notify() => notifyListeners();
}
