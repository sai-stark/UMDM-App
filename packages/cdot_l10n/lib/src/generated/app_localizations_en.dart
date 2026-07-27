// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'CDOT UMDM';

  @override
  String get launcherTitle => 'CDOT Launcher';

  @override
  String get actionRetry => 'Retry';

  @override
  String get actionCancel => 'Cancel';

  @override
  String get actionContinue => 'Continue';

  @override
  String get actionTryAgain => 'Try again';

  @override
  String get actionGoBack => 'Go back';

  @override
  String get actionOpen => 'Open';

  @override
  String get actionInstall => 'Install';

  @override
  String get actionUpdate => 'Update';

  @override
  String get actionSubmit => 'Submit';

  @override
  String get actionNew => 'New';

  @override
  String get actionRefresh => 'Refresh';

  @override
  String get actionDelete => 'Delete';

  @override
  String get valueUnknown => 'Unknown';

  @override
  String get valueNone => '—';

  @override
  String get navHome => 'Home';

  @override
  String get navApps => 'Apps';

  @override
  String get navInbox => 'Inbox';

  @override
  String get navDevice => 'Device';

  @override
  String get navSettings => 'Settings';

  @override
  String get postureSecureCompliant => 'Secure & compliant';

  @override
  String postureMeetsPolicyWith(String posture) {
    return 'Meets policy · $posture posture';
  }

  @override
  String get postureMeetsEveryRequirement => 'Meets every policy requirement';

  @override
  String postureCompliantAdvisories(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Compliant · $count advisories',
      one: 'Compliant · 1 advisory',
    );
    return '$_temp0';
  }

  @override
  String get postureMinorNotes => 'Minor policy notes — no action needed';

  @override
  String get postureMinorNotesBelow =>
      'Minor policy notes below — no action needed';

  @override
  String get postureNotCompliant => 'Not compliant';

  @override
  String postureIssuesNeedAttention(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count issues need attention',
      one: '1 issue needs attention',
    );
    return '$_temp0';
  }

  @override
  String get metricRam => 'RAM';

  @override
  String get metricStorage => 'Storage';

  @override
  String get metricBattery => 'Battery';

  @override
  String get metricCaptionUsed => 'used';

  @override
  String get metricCaptionCharging => 'charging';

  @override
  String get metricCaptionOnBattery => 'on battery';

  @override
  String get metricCaptionChargingCapitalized => 'Charging';

  @override
  String get metricCaptionOnBatteryCapitalized => 'On battery';

  @override
  String get deviceFallbackName => 'Managed device';

  @override
  String get homeErrorTitle => 'Could not reach your device record';

  @override
  String get homeYourDevice => 'YOUR DEVICE';

  @override
  String get homeYourDeviceOnline => 'YOUR DEVICE · ONLINE';

  @override
  String get homeSectionManage => 'Manage';

  @override
  String get homeDeviceDetailsTitle => 'Device details';

  @override
  String get homeDeviceDetailsSubtitle => 'Hardware, OS, storage & network';

  @override
  String get homeSecurityPolicyTitle => 'Security policy';

  @override
  String get homeSecurityPolicySubtitle => 'What your organization manages';

  @override
  String get homeLocationTitle => 'Location';

  @override
  String get homeLocationSubtitle => 'Geo-tracking status';

  @override
  String get homeReportIssueTitle => 'Report an issue';

  @override
  String get homeReportIssueSubtitle => 'Contact IT support';

  @override
  String get homeSectionWorkApps => 'Work apps';

  @override
  String get homeBrowse => 'Browse';

  @override
  String get homeSeeAll => 'See all';

  @override
  String get homeNoManagedApps => 'No managed apps available';

  @override
  String get homeAppFallbackName => 'App';

  @override
  String get deviceScreenTitle => 'Device';

  @override
  String get deviceErrorTitle => 'Could not load device info';

  @override
  String get deviceEyebrowManaged => 'Managed device';

  @override
  String get sectionReports => 'Reports';

  @override
  String get sectionDetails => 'Details';

  @override
  String get sectionTools => 'Tools';

  @override
  String get rowDeviceSummaryTitle => 'Device summary';

  @override
  String get rowDeviceSummarySubtitle =>
      'Full hardware, OS & compliance report';

  @override
  String get rowManagementProfileTitle => 'Management profile';

  @override
  String get rowManagementProfileSubtitle =>
      'Policies, apps & restrictions from IT';

  @override
  String get rowGeotrackingTitle => 'Geotracking';

  @override
  String get rowGeotrackingSubtitle => 'Verify real-time coordinates';

  @override
  String get rowComplianceTitle => 'Compliance';

  @override
  String get rowComplianceSubtitle => 'Checks against your policy';

  @override
  String get rowEmmConfigTitle => 'EMM config';

  @override
  String get rowEmmConfigSubtitle => 'Inspect corporate restrictions';

  @override
  String get deviceSummaryTitle => 'Device summary';

  @override
  String get deviceSummaryErrorTitle => 'Could not load device summary';

  @override
  String get deviceSummaryEyebrow => 'Device report';

  @override
  String get sectionIdentity => 'Identity';

  @override
  String get sectionEnrollment => 'Enrollment';

  @override
  String get sectionSoftware => 'Software';

  @override
  String get sectionNetwork => 'Network';

  @override
  String get sectionDisplay => 'Display';

  @override
  String get sectionComplianceNotes => 'Compliance notes';

  @override
  String sectionSim(String carrier) {
    return 'SIM · $carrier';
  }

  @override
  String get specSerial => 'Serial';

  @override
  String get specDeviceId => 'Device ID';

  @override
  String get specProduct => 'Product';

  @override
  String get specFormFactor => 'Form factor';

  @override
  String get specEnrolled => 'Enrolled';

  @override
  String get specOwnership => 'Ownership';

  @override
  String get specManagement => 'Management';

  @override
  String get specPolicy => 'Policy';

  @override
  String get specOperator => 'Operator';

  @override
  String get specImei => 'IMEI';

  @override
  String get specBuild => 'Build';

  @override
  String get specSecurityPatch => 'Security patch';

  @override
  String get specSystemUpdate => 'System update';

  @override
  String get specPolicyApp => 'Policy app';

  @override
  String get specBootloader => 'Bootloader';

  @override
  String get specKernel => 'Kernel';

  @override
  String get specLanguage => 'Language';

  @override
  String get specWifiMac => 'Wi-Fi MAC';

  @override
  String get specActivation => 'Activation';

  @override
  String get specConfig => 'Config';

  @override
  String get specIccid => 'ICCID';

  @override
  String get specResolution => 'Resolution';

  @override
  String get specRefreshRate => 'Refresh rate';

  @override
  String get specDensity => 'Density';

  @override
  String get specState => 'State';

  @override
  String get specVersion => 'Version';

  @override
  String get specSize => 'Size';

  @override
  String get specPackage => 'Package';

  @override
  String get specSetting => 'Setting';

  @override
  String unitHz(String value) {
    return '$value Hz';
  }

  @override
  String unitDpi(String value) {
    return '$value dpi';
  }

  @override
  String get complianceTitle => 'Compliance';

  @override
  String get complianceErrorTitle => 'Could not load compliance';

  @override
  String complianceDetailsCount(int count) {
    return 'Details · $count';
  }

  @override
  String get complianceNoIssuesTitle => 'No compliance issues';

  @override
  String get complianceNoIssuesBody =>
      'This device meets every policy requirement.';

  @override
  String get appsTitle => 'Apps';

  @override
  String get appsErrorTitle => 'Could not load apps';

  @override
  String get appsEmptyTitle => 'No applications';

  @override
  String get appsEmptyBody =>
      'Applications installed on this device will appear here.';

  @override
  String get appsEyebrowInstalled => 'Installed apps';

  @override
  String appsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count applications',
      one: '1 application',
    );
    return '$_temp0';
  }

  @override
  String get appsReportedByDevice => 'Reported by this device';

  @override
  String get appStateInstalled => 'Installed';

  @override
  String get appStateRemoved => 'Removed';

  @override
  String get appStateInstalling => 'Installing';

  @override
  String get appStateAvailable => 'Available';

  @override
  String get appStateUpdateAvailable => 'Update available';

  @override
  String get appStateRequired => 'Required';

  @override
  String get appStateBlocked => 'Blocked';

  @override
  String get appStateInstallFailed => 'Install failed';

  @override
  String get appStateFailed => 'Failed';

  @override
  String get appDetailTitle => 'App';

  @override
  String get appNotFoundTitle => 'App not found';

  @override
  String get appNotFoundBody => 'The app you tried to open no longer exists.';

  @override
  String get sectionPermissions => 'Permissions';

  @override
  String get messagesTitle => 'Messages';

  @override
  String messagesUnreadCount(int count) {
    return '$count new';
  }

  @override
  String get messagesEmptyTitle => 'No messages yet';

  @override
  String get messagesEmptyBody => 'Announcements from IT will appear here.';

  @override
  String get messagesSectionUnread => 'Unread';

  @override
  String get messagesSectionEarlier => 'Earlier';

  @override
  String get messagesMarkRead => 'Mark read';

  @override
  String get messagePriorityUrgent => 'Urgent';

  @override
  String get messagePriorityImportant => 'Important';

  @override
  String get messageTitle => 'Message';

  @override
  String get messageNotFoundTitle => 'Message not found';

  @override
  String get messageNotFoundBody => 'This message may have been removed.';

  @override
  String get messageAcknowledge => 'Acknowledge';

  @override
  String get messageAcknowledged => 'Acknowledged';

  @override
  String messageSemanticUnread(String sender, String subject) {
    return 'Unread message from $sender: $subject';
  }

  @override
  String messageSemanticRead(String sender, String subject) {
    return 'Read message from $sender: $subject';
  }

  @override
  String get supportTitle => 'Support';

  @override
  String get supportSectionContactIt => 'Contact IT';

  @override
  String get supportCallHelpdesk => 'Call helpdesk';

  @override
  String get supportEmailIt => 'Email IT';

  @override
  String get supportSectionReportIssue => 'Report an issue';

  @override
  String get supportSectionFaq => 'FAQ';

  @override
  String get supportSectionAbout => 'About';

  @override
  String get supportFaqResetQuestion => 'How do I reset my enrollment?';

  @override
  String get supportFaqResetAnswer =>
      'Contact IT — for security reasons you cannot reset enrollment yourself.';

  @override
  String get supportFaqRequiredQuestion => 'Why is an app marked Required?';

  @override
  String get supportFaqRequiredAnswer =>
      'Your administrator has configured this app as mandatory for your role.';

  @override
  String get supportFaqDataQuestion => 'What data does MDM collect?';

  @override
  String get supportFaqDataAnswer =>
      'Device identifiers, compliance state, and list of managed apps. See the privacy policy for details.';

  @override
  String get supportTermsOfService => 'Terms of service';

  @override
  String get supportPrivacyPolicy => 'Privacy policy';

  @override
  String get supportSubmitted => 'Thanks — IT will follow up shortly.';

  @override
  String get supportCategory => 'Category';

  @override
  String get supportCategoryApp => 'App issue';

  @override
  String get supportCategoryNetwork => 'Network issue';

  @override
  String get supportCategoryDevice => 'Device issue';

  @override
  String get supportCategoryPolicy => 'Policy question';

  @override
  String get supportCategoryOther => 'Other';

  @override
  String get supportDescribeLabel => 'Describe the issue';

  @override
  String get supportDescribeHint => 'What happened and when?';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsAccount => 'Account';

  @override
  String get settingsAccountUnavailable => 'User details not available';

  @override
  String get settingsSectionAppearance => 'Appearance';

  @override
  String get settingsTheme => 'Theme';

  @override
  String get themeAuto => 'Auto';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get settingsSectionLanguage => 'Language';

  @override
  String get languageSystemDefault => 'System default';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageHindi => 'हिन्दी (Hindi)';

  @override
  String get settingsSectionNotifications => 'Notifications';

  @override
  String get notifAnnouncements => 'Announcements';

  @override
  String get notifCompliance => 'Compliance reminders';

  @override
  String get notifAppUpdates => 'App update alerts';

  @override
  String get notifMaintenance => 'Maintenance windows';

  @override
  String get settingsSectionDataSync => 'Data & Sync';

  @override
  String get settingsLastSynced => 'Last synced';

  @override
  String get settingsSyncInterval => 'Sync interval';

  @override
  String settingsSyncIntervalValue(int seconds) {
    return 'Cached data refreshes every ${seconds}s';
  }

  @override
  String get lastSyncedNever => 'Never — no data fetched yet';

  @override
  String get lastSyncedJustNow => 'Just now';

  @override
  String lastSyncedMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count min ago',
      one: '1 min ago',
    );
    return '$_temp0';
  }

  @override
  String lastSyncedHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hr ago',
      one: '1 hr ago',
    );
    return '$_temp0';
  }

  @override
  String lastSyncedDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days ago',
      one: '1 day ago',
    );
    return '$_temp0';
  }

  @override
  String lastSyncedStamp(String ago, String stamp) {
    return '$ago  ·  $stamp';
  }

  @override
  String get settingsSectionAbout => 'About';

  @override
  String get settingsAboutThisApp => 'About this app';

  @override
  String get settingsAppVersion => 'C-DOT MDM v1.0.0';

  @override
  String get settingsSecurityDebug => 'Security debug';

  @override
  String get settingsSecurityDebugSubtitle =>
      'Keystore, DPoP & integrity (debug)';

  @override
  String get settingsNetworkLogs => 'Network logs';

  @override
  String get settingsNetworkLogsSubtitle => 'Raw payloads & connection history';

  @override
  String get settingsUnenroll => 'UnEnroll';

  @override
  String get aboutTitle => 'About';

  @override
  String get aboutVersion => 'Version 1.0.0 · build 1';

  @override
  String get aboutOpenSourceLicenses => 'Open-source licenses';

  @override
  String get locationTitle => 'Geotracking Diagnostics';

  @override
  String get locationPermissionRequiredTitle => 'Location Access Required';

  @override
  String get locationPermissionRequiredBody =>
      'CDOT MDM uses location signals to ensure compliance and corporate resource protection.';

  @override
  String get locationPermissionRequiredAction => 'Enable Location';

  @override
  String get locationPermissionDeniedTitle => 'Permission Denied';

  @override
  String get locationPermissionDeniedBody =>
      'Location access was denied. Please allow location permissions to use geotracking diagnostics.';

  @override
  String get locationPermissionDeniedAction => 'Retry Permission Request';

  @override
  String get locationPermissionBlockedTitle => 'Permission Blocked';

  @override
  String get locationPermissionBlockedBody =>
      'Location permission is blocked permanently. Please enable it in system app settings.';

  @override
  String get locationPermissionBlockedAction => 'Open App Settings';

  @override
  String get locationServiceDisabledTitle => 'GPS Service Disabled';

  @override
  String get locationServiceDisabledBody =>
      'System location services are currently turned off. Please turn them on in your settings.';

  @override
  String get locationServiceDisabledAction => 'Enable Location Services';

  @override
  String get locationSessionExpiredTitle => 'Secure Session Expired';

  @override
  String get locationSessionExpiredBody =>
      'Your short-lived DPoP-bound access token (2-minute lifetime) has expired on the EMM server. Re-authenticate to perform a fresh cryptographic handoff.';

  @override
  String get locationSessionExpiredAction => 'Authenticate & Re-Login';

  @override
  String locationFetchFailed(String error) {
    return 'Failed to acquire location: $error';
  }

  @override
  String get locationUnknownError => 'Unknown error';

  @override
  String get locationSectionCoordinates => 'GPS Coordinates';

  @override
  String get locationLatitude => 'Latitude';

  @override
  String get locationLongitude => 'Longitude';

  @override
  String get locationAccuracy => 'Accuracy';

  @override
  String get locationSectionAltitudeSpeed => 'Altitude & Speed';

  @override
  String get locationAltitude => 'Altitude';

  @override
  String get locationSpeed => 'Speed';

  @override
  String get locationViewInMaps => 'View in Maps';

  @override
  String get locationViewInMapsSubtitle =>
      'Open these coordinates in your maps app';

  @override
  String get locationSectionGeocoded => 'Geocoded Address';

  @override
  String get locationResolvedAddress => 'Resolved Address';

  @override
  String get locationMapsUnavailable => 'Could not open a maps app.';

  @override
  String locationMapsError(String error) {
    return 'Could not open maps: $error';
  }

  @override
  String unitMeters(String value) {
    return '$value meters';
  }

  @override
  String unitMetersPerSecond(String value) {
    return '$value m/s';
  }

  @override
  String get enrollTitle => 'Enroll your device';

  @override
  String get enrollSubtitle =>
      'Choose how you want to connect to your organization.';

  @override
  String get enrollQrTitle => 'Scan QR code';

  @override
  String get enrollQrBody => 'Point the camera at the QR code provided by IT.';

  @override
  String get enrollQrBadge => 'Recommended';

  @override
  String get enrollUrlOptionTitle => 'Enter enrollment URL';

  @override
  String get enrollUrlOptionBody =>
      'Type the enrollment URL sent to you by IT.';

  @override
  String get enrollSkipDebug => 'Skip enrollment (debug)';

  @override
  String get enrollSkipDebugSemantic => 'Skip enrollment, debug only';

  @override
  String get enrollUrlHeading => 'Enter enrollment URL';

  @override
  String get enrollUrlBody =>
      'Paste the enrollment URL your IT team sent you. We\'ll hand it to Android to set up your secure work profile.';

  @override
  String get enrollUrlLabel => 'Enrollment URL';

  @override
  String get enrollUrlHint =>
      'https://enterprise.google.com/android/enroll?et=…';

  @override
  String get enrollUrlStart => 'Start enrollment';

  @override
  String get enrollUrlErrorEmpty => 'Enter the enrollment URL provided by IT.';

  @override
  String get enrollUrlErrorInvalid =>
      'That doesn\'t look like a valid enrollment URL — it should start with https://';

  @override
  String get qrScanHint => 'Point your camera at the QR code provided by IT.';

  @override
  String get qrPermissionDenied =>
      'Camera permission is required to scan the QR code. Enable it in Settings and try again.';

  @override
  String get qrCameraUnavailable => 'Unable to start the camera.';

  @override
  String get handoffHeading => 'Finish enrollment in Android';

  @override
  String get handoffBody =>
      'We handed your enrollment code to Android Device Policy, which will create your secure work profile.';

  @override
  String get handoffStep1 =>
      'Follow the on-screen Android setup to create the work profile.';

  @override
  String get handoffStep2 =>
      'The managed app reinstalls automatically inside the work profile.';

  @override
  String get handoffStep3 =>
      'Open the app from your work profile — it enrols and signs you in automatically.';

  @override
  String get handoffOpenSetup => 'Open Android setup';

  @override
  String get handoffOpening => 'Opening…';

  @override
  String get handoffChooseAnother => 'Choose another method';

  @override
  String get handoffErrorTitle => 'Could not start enrollment';

  @override
  String get handoffInvalidQr =>
      'This QR is not a work-profile enrollment link. Fully-managed device codes can only be used during the Android setup wizard after a factory reset.';

  @override
  String get handoffCouldNotOpen =>
      'Couldn\'t open the Android enrollment flow. Make sure Android Device Policy is available, then try again.';

  @override
  String handoffFailed(String error) {
    return 'Failed to start enrollment: $error';
  }

  @override
  String get profileTitle => 'Management profile';

  @override
  String get profileErrorTitle => 'Could not load profile';

  @override
  String get profileFallbackName => 'Profile';

  @override
  String get profileManagedByOrg => 'Managed by your organization';

  @override
  String profileManagedByOrgWithMode(String mode) {
    return '$mode · managed by your organization';
  }

  @override
  String profileDeviceCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count devices',
      one: '1 device',
    );
    return '$_temp0';
  }

  @override
  String profileUpdatedOn(String date) {
    return 'updated $date';
  }

  @override
  String get sectionSupport => 'Support';

  @override
  String get sectionGeneralSettings => 'General settings';

  @override
  String get sectionAppearance => 'Appearance';

  @override
  String get sectionPasscode => 'Passcode';

  @override
  String sectionManagedApps(int count) {
    return 'Managed apps · $count';
  }

  @override
  String get sectionRestrictions => 'Restrictions';

  @override
  String get specAppPermissions => 'App permissions';

  @override
  String get specScreenCapture => 'Screen capture';

  @override
  String get specSystemUpdates => 'System updates';

  @override
  String get specUpdateWindow => 'Update window';

  @override
  String get specFreezePeriods => 'Freeze periods';

  @override
  String get specIconSize => 'Icon size';

  @override
  String get specOrientation => 'Orientation';

  @override
  String get specSignature => 'Signature';

  @override
  String get specComplexity => 'Complexity';

  @override
  String get specStrongAuthTimeout => 'Strong-auth timeout';

  @override
  String get valueBlocked => 'Blocked';

  @override
  String get valueAllowed => 'Allowed';

  @override
  String get installTypeRequired => 'Required';

  @override
  String get installTypeInstalled => 'Installed';

  @override
  String get installTypeAvailable => 'Available';

  @override
  String get installTypeBlocked => 'Blocked';

  @override
  String get launcherOrganization => 'Organization';

  @override
  String get launcherAdminExit => 'Admin exit';

  @override
  String get launcherWebKioskPlaceholder =>
      'Web kiosk placeholder — the native build will embed a WebView here.';

  @override
  String get launcherSingleAppMode => 'Single-app mode';

  @override
  String get launcherDeviceLocked => 'Device locked';

  @override
  String launcherDeviceLockedWithOrg(String organization) {
    return '$organization — device locked';
  }

  @override
  String get launcherUnlocksWhenPolicyAllows => 'Unlocks when policy allows';

  @override
  String launcherUnlocksAt(String time) {
    return 'Unlocks at $time';
  }

  @override
  String get launcherNeedHelp => 'Need help?';

  @override
  String launcherSingleAppPinnedTo(String app) {
    return 'This device is pinned to $app. Contact IT if you need access to other apps.';
  }

  @override
  String get launcherSingleAppFallback => 'your pinned app';

  @override
  String launcherEnterPasscode(int length) {
    return 'Enter $length-digit admin passcode';
  }

  @override
  String get launcherNoAppsTitle => 'No apps yet';

  @override
  String get launcherNoAppsBody =>
      'Your administrator has not assigned any apps.';

  @override
  String get launcherIncorrectPasscode => 'Incorrect passcode';

  @override
  String get launcherTooManyAttempts => 'Too many attempts — try again shortly';

  @override
  String get launcherBatteryUnknown => 'Battery level unknown';

  @override
  String launcherBatteryPercent(int percent) {
    return 'Battery $percent percent';
  }

  @override
  String get launcherWifiUnknown => 'Wi-Fi status unknown';

  @override
  String get launcherWifiConnected => 'Wi-Fi connected';

  @override
  String get launcherWifiDisconnected => 'Wi-Fi disconnected';
}
