import 'package:cdot_companion_features/cdot_companion_features.dart';
import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers/app_providers.dart';
import 'router/app_router.dart';

class CdotMdmApp extends ConsumerWidget {
  const CdotMdmApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enrolled = ref.watch(enrollmentCompleteProvider);
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);
    final locale = ref.watch(localeProvider);

    // Eagerly watch the background geotracking sync loop provider when logged in/enrolled
    if (enrolled) {
      // Run the post-enrollment agent handshake once (Phases 3–5: DPoP key +
      // agentId event → integrity assembly → hardened handoff).
      ref.watch(agentHandshakeProvider);
      // Telemetry itself runs in the foreground service's isolate, not here.
      // This only makes sure that service is up and forwards managed-config
      // changes to it — see BackgroundTrackingService.
      ref.watch(backgroundTrackingProvider);
      // Activate the managed-config delegation pipeline. Subscribes to
      // ACTION_APPLICATION_RESTRICTIONS_CHANGED and auto-resolves wildcards.
      ref.watch(managedConfigProvider);
    }

    // Configure EMM session expiration handler to log out user automatically
    PayloadService.onSessionExpired = () {
      if (ref.read(enrollmentCompleteProvider)) {
        ref.read(enrollmentCompleteProvider.notifier).state = false;
        debugPrint('[CdotMdmApp] User session expired! Redirecting to Login screen.');
      }
    };

    return MaterialApp.router(
      title: 'CDOT UMDM',
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      routerConfig: router,
      locale: locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: kSupportedLocales,
      builder: (context, child) {
        final Widget content = child ?? const SizedBox.shrink();
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: MediaQuery.textScalerOf(context).clamp(
              maxScaleFactor: 2.0,
            ),
          ),
          // Only once enrolled: the enrollment screens themselves have no
          // reason to demand location, and asking before the user knows what
          // this app is would be the wrong order.
          child: enrolled
              ? BackgroundLocationGate(child: content)
              : content,
        );
      },
    );
  }
}
