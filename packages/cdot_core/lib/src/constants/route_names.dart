/// Central registry of route paths used by the GoRouter configuration in
/// `cdot_mdm_app`. Keeping them here lets feature packages navigate without
/// string-coupling to the app layer.
abstract final class RouteNames {
  static const splash = '/';

  // Enrollment
  static const enrollMethod = '/enroll/method';
  static const enrollScan = '/enroll/scan';
  static const enrollUrl = '/enroll/url';
  static const enrollHandoff = '/enroll/handoff';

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
  static const deviceSummary = '/device/info/summary';
  static const deviceProfile = '/device/info/profile';

  // Settings
  static const account = '/settings/account';
  static const about = '/settings/about';
  static const securityDebug = '/settings/security-debug';
  static const networkLogs = '/settings/network-logs';

  // Launcher
  static const launcher = '/launcher';
  static const launcherExit = '/launcher/exit';
  static const launcherKioskWeb = '/launcher/web';
  static const launcherLocked = '/launcher/locked';

  static String appDetailFor(String id) => '/apps/$id';
  static String messageDetailFor(String id) => '/messages/$id';
}
