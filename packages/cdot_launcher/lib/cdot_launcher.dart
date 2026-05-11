/// Public surface of the CDOT launcher package.
///
/// Consumers (main MDM app, standalone launcher app) depend on this barrel
/// and inject a concrete [LauncherController] via Riverpod override.
library cdot_launcher;

export 'src/controller/android_launcher_controller.dart';
export 'src/controller/launcher_controller.dart';
export 'src/mock/mock_launcher_controller.dart';
export 'src/screens/exit_passcode_screen.dart';
export 'src/screens/kiosk_single_app_screen.dart';
export 'src/screens/kiosk_web_screen.dart';
export 'src/screens/launcher_home_screen.dart';
export 'src/screens/locked_screen.dart';
export 'src/screens/sso_auth_screen.dart';
export 'src/state/launcher_providers.dart';
export 'src/state/logger_provider.dart';
export 'src/state/managed_config_provider.dart';
export 'src/state/sso_session_provider.dart';
export 'src/widgets/app_grid.dart';
export 'src/widgets/app_tile.dart';
export 'src/widgets/launcher_bottom_bar.dart';
export 'src/widgets/launcher_status_bar.dart';
export 'src/widgets/wallpaper_background.dart';
