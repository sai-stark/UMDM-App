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
  final enrolled = ref.watch(enrollmentCompleteProvider);
  final kioskMode = ref.watch(kioskModeProvider);
  final silentCheck = ref.watch(silentEnrollmentCheckProvider);

  // Auto-complete enrollment when device was provisioned by IT via managed config.
  // This runs once when silentCheck resolves to silentEnrollment.
  silentCheck.whenData((result) {
    if (result == EnrollmentCheckResult.silentEnrollment &&
        !ref.read(enrollmentCompleteProvider)) {
      debugPrint('[Router] Silent enrollment detected — bypassing login screen.');
      ref.read(enrollmentCompleteProvider.notifier).state = true;
    }
  });

  return GoRouter(
    initialLocation: RouteNames.splash,
    debugLogDiagnostics: false,
    navigatorKey: _rootNavigatorKey,
    redirect: (context, state) {
      final String loc = state.matchedLocation;
      final isEnrollRoute = loc.startsWith('/enroll');

      // While the silent enrollment check is still loading, stay on splash.
      if (silentCheck.isLoading) {
        return loc == RouteNames.splash ? null : RouteNames.splash;
      }

      if (!enrolled) {
        return isEnrollRoute ? null : RouteNames.enrollWelcome;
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
        path: RouteNames.enrollWelcome,
        builder: (context, _) => WelcomeScreen(
          onGetStarted: () => context.go(RouteNames.enrollMethod),
          onSignIn: () => context.go(RouteNames.enrollMethod),
        ),
      ),
      GoRoute(
        path: RouteNames.enrollMethod,
        builder: (context, _) => EnrollMethodScreen(
          onMethodChosen: (_) => context.go(RouteNames.enrollProgress),
        ),
      ),
      GoRoute(
        path: RouteNames.enrollProgress,
        builder: (context, _) => EnrollProgressScreen(
          onCompleted: () => context.go(RouteNames.enrollSuccess),
        ),
      ),
      GoRoute(
        path: RouteNames.enrollSuccess,
        builder: (context, _) => EnrollSuccessScreen(
          onContinue: () {
            ref.read(enrollmentCompleteProvider.notifier).state = true;
            context.go(RouteNames.home);
          },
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
                  onSeeAllMessages: () => context.go(RouteNames.messages),
                  onSeeAllApps: () => context.go(RouteNames.apps),
                  onComplianceTap: () =>
                      context.push(RouteNames.deviceCompliance),
                  onLockDevice: () {},
                  onSyncNow: () {},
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
                builder: (context, _) => ComplianceScreen(
                  onFixTap: (check) {
                    final route = check.fixActionRoute;
                    if (route != null) context.push(route);
                  },
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.apps,
                builder: (context, _) => AppCatalogScreen(
                  onOpenApp: (id) =>
                      context.push(RouteNames.appDetailFor(id)),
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
                  onOpen: (id) =>
                      context.push(RouteNames.messageDetailFor(id)),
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
                    path: 'tracking',
                    builder: (_, __) => const LocationDetailsScreen(),
                  ),
                  GoRoute(
                    path: 'debug-config',
                    builder: (_, __) => const DebugConfigScreen(),
                  ),
                  GoRoute(
                    path: 'network-logs',
                    builder: (_, __) => const NetworkLogScreen(),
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
                  onSignOut: () {
                    ref.read(enrollmentCompleteProvider.notifier).state =
                        false;
                    context.go(RouteNames.enrollWelcome);
                  },
                ),
                routes: [
                  GoRoute(
                    path: 'about',
                    builder: (_, __) => const AboutScreen(),
                  ),
                  GoRoute(
                    path: 'security-debug',
                    builder: (_, __) => const SecurityDebugScreen(),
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

final GlobalKey<NavigatorState> _rootNavigatorKey =
    GlobalKey<NavigatorState>();
