/// Central registry of route paths used by the GoRouter configuration in
/// `cdot_mdm_app`. Keeping them here lets feature packages navigate without
/// string-coupling to the app layer.
abstract final class RouteNames {
  static const splash = '/';

  // Enrollment
  static const enrollMethod = '/enroll/method';
  static const enrollScan = '/enroll/scan';
  static const enrollHandoff = '/enroll/handoff';
  static const enrollProgress = '/enroll/progress';
  static const enrollSuccess = '/enroll/success';

  // Main shell tabs
  static const home = '/home';
  static const apps = '/apps';
  static const messages = '/messages';
  static const support = '/support';
  static const settings = '/settings';

  // Detail routes
  static const appDetail = '/apps/:id';
  static const messageDetail = '/messages/:id';

  // Device
  static const deviceInfo = '/device/info';
  static const deviceCompliance = '/device/compliance';

  // Settings
  static const about = '/settings/about';
  static const securityDebug = '/settings/security-debug';

  // Launcher
  static const launcher = '/launcher';
  static const launcherExit = '/launcher/exit';
  static const launcherKioskWeb = '/launcher/web';
  static const launcherLocked = '/launcher/locked';

  static String appDetailFor(String id) => '/apps/$id';
  static String messageDetailFor(String id) => '/messages/$id';
}
