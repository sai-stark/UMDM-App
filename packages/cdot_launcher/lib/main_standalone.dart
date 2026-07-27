import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'src/screens/exit_passcode_screen.dart';
import 'src/screens/launcher_home_screen.dart';

/// Entry point used when the launcher is compiled as a standalone APK
/// (`apps/cdot_launcher_app`). Bootstraps a minimal [MaterialApp] with the
/// design-system theme and a single [Navigator] rooted at
/// [LauncherHomeScreen].
void runLauncherStandalone() {
  runApp(const ProviderScope(child: _StandaloneLauncherApp()));
}

class _StandaloneLauncherApp extends StatelessWidget {
  const _StandaloneLauncherApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CDOT Launcher',
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: kSupportedLocales,
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: MediaQuery.textScalerOf(context).clamp(
              maxScaleFactor: 2.0,
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: Builder(
        builder: (context) => LauncherHomeScreen(
          onExit: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => ExitPasscodeScreen(
                onSuccess: () => Navigator.of(context).pop(),
                onCancel: () => Navigator.of(context).pop(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
