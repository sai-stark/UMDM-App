import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_hi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('hi')
  ];

  /// Top-level app title.
  ///
  /// In en, this message translates to:
  /// **'CDOT UMDM'**
  String get appTitle;

  /// No description provided for @launcherTitle.
  ///
  /// In en, this message translates to:
  /// **'CDOT Launcher'**
  String get launcherTitle;

  /// Screen-reader announcement while a skeleton placeholder stands in for content that is still being fetched.
  ///
  /// In en, this message translates to:
  /// **'Loading content'**
  String get commonLoading;

  /// Error headline when the device has no network path at all, so the request was never sent.
  ///
  /// In en, this message translates to:
  /// **'No internet connection'**
  String get errorOfflineTitle;

  /// Error body asking the user to connect. Must state the action to take, not just the fault.
  ///
  /// In en, this message translates to:
  /// **'This device isn\'t connected to the internet. Connect to Wi-Fi or mobile data, then try again.'**
  String get errorOfflineMessage;

  /// Error headline when the device is connected but the management server did not answer in time.
  ///
  /// In en, this message translates to:
  /// **'Request timed out'**
  String get errorTimeoutTitle;

  /// Error body for a request that timed out while the device had a network connection.
  ///
  /// In en, this message translates to:
  /// **'The management server didn\'t respond in time. Check your connection and try again.'**
  String get errorTimeoutMessage;

  /// Headline shown instead of an error while the management console is still registering this device, which it does on its own shortly after enrollment.
  ///
  /// In en, this message translates to:
  /// **'Sync in progress'**
  String get syncPendingTitle;

  /// Body for the first-sync waiting state. Must reassure rather than instruct: the app retries automatically.
  ///
  /// In en, this message translates to:
  /// **'This device is still finishing its first sync with the management console. It usually takes about a minute. The app keeps checking on its own, so there is nothing you need to do.'**
  String get syncPendingMessage;

  /// Headline once the first sync has run past its usual minute and is still not complete.
  ///
  /// In en, this message translates to:
  /// **'Still syncing'**
  String get syncPendingSlowTitle;

  /// Body once the first sync is overdue. Names the escalation path without declaring a failure.
  ///
  /// In en, this message translates to:
  /// **'The first sync is taking longer than usual. The app is still checking. If it hasn\'t finished in a few minutes, contact your IT administrator.'**
  String get syncPendingSlowMessage;

  /// Optional button on the first-sync waiting state for a user who would rather retry immediately than wait for the next automatic check.
  ///
  /// In en, this message translates to:
  /// **'Check now'**
  String get actionCheckNow;

  /// No description provided for @actionRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get actionRetry;

  /// No description provided for @actionCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get actionCancel;

  /// No description provided for @actionContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get actionContinue;

  /// No description provided for @actionTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get actionTryAgain;

  /// No description provided for @actionGoBack.
  ///
  /// In en, this message translates to:
  /// **'Go back'**
  String get actionGoBack;

  /// No description provided for @actionOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get actionOpen;

  /// No description provided for @actionInstall.
  ///
  /// In en, this message translates to:
  /// **'Install'**
  String get actionInstall;

  /// No description provided for @actionUpdate.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get actionUpdate;

  /// No description provided for @actionSubmit.
  ///
  /// In en, this message translates to:
  /// **'Submit'**
  String get actionSubmit;

  /// No description provided for @actionNew.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get actionNew;

  /// No description provided for @actionRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get actionRefresh;

  /// No description provided for @actionDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get actionDelete;

  /// No description provided for @valueUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get valueUnknown;

  /// No description provided for @valueNone.
  ///
  /// In en, this message translates to:
  /// **'—'**
  String get valueNone;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navApps.
  ///
  /// In en, this message translates to:
  /// **'Apps'**
  String get navApps;

  /// No description provided for @navInbox.
  ///
  /// In en, this message translates to:
  /// **'Inbox'**
  String get navInbox;

  /// No description provided for @navDevice.
  ///
  /// In en, this message translates to:
  /// **'Device'**
  String get navDevice;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @postureSecureCompliant.
  ///
  /// In en, this message translates to:
  /// **'Secure & compliant'**
  String get postureSecureCompliant;

  /// No description provided for @postureMeetsPolicyWith.
  ///
  /// In en, this message translates to:
  /// **'Meets policy · {posture} posture'**
  String postureMeetsPolicyWith(String posture);

  /// No description provided for @postureMeetsEveryRequirement.
  ///
  /// In en, this message translates to:
  /// **'Meets every policy requirement'**
  String get postureMeetsEveryRequirement;

  /// No description provided for @postureCompliantAdvisories.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Compliant · 1 advisory} other{Compliant · {count} advisories}}'**
  String postureCompliantAdvisories(int count);

  /// No description provided for @postureMinorNotes.
  ///
  /// In en, this message translates to:
  /// **'Minor policy notes, no action needed'**
  String get postureMinorNotes;

  /// No description provided for @postureMinorNotesBelow.
  ///
  /// In en, this message translates to:
  /// **'Minor policy notes below, no action needed'**
  String get postureMinorNotesBelow;

  /// No description provided for @postureNotCompliant.
  ///
  /// In en, this message translates to:
  /// **'Not compliant'**
  String get postureNotCompliant;

  /// No description provided for @postureIssuesNeedAttention.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 issue needs attention} other{{count} issues need attention}}'**
  String postureIssuesNeedAttention(int count);

  /// No description provided for @metricRam.
  ///
  /// In en, this message translates to:
  /// **'RAM'**
  String get metricRam;

  /// No description provided for @metricStorage.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get metricStorage;

  /// No description provided for @metricBattery.
  ///
  /// In en, this message translates to:
  /// **'Battery'**
  String get metricBattery;

  /// No description provided for @metricCaptionUsed.
  ///
  /// In en, this message translates to:
  /// **'used'**
  String get metricCaptionUsed;

  /// No description provided for @metricCaptionCharging.
  ///
  /// In en, this message translates to:
  /// **'charging'**
  String get metricCaptionCharging;

  /// No description provided for @metricCaptionOnBattery.
  ///
  /// In en, this message translates to:
  /// **'on battery'**
  String get metricCaptionOnBattery;

  /// No description provided for @metricCaptionChargingCapitalized.
  ///
  /// In en, this message translates to:
  /// **'Charging'**
  String get metricCaptionChargingCapitalized;

  /// No description provided for @metricCaptionOnBatteryCapitalized.
  ///
  /// In en, this message translates to:
  /// **'On battery'**
  String get metricCaptionOnBatteryCapitalized;

  /// No description provided for @deviceFallbackName.
  ///
  /// In en, this message translates to:
  /// **'Managed device'**
  String get deviceFallbackName;

  /// No description provided for @homeErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Could not reach your device record'**
  String get homeErrorTitle;

  /// No description provided for @homeGreetingMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get homeGreetingMorning;

  /// No description provided for @homeGreetingAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get homeGreetingAfternoon;

  /// No description provided for @homeGreetingEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get homeGreetingEvening;

  /// No description provided for @homeSyncedAgo.
  ///
  /// In en, this message translates to:
  /// **'synced {ago}'**
  String homeSyncedAgo(String ago);

  /// No description provided for @homeNotSyncedYet.
  ///
  /// In en, this message translates to:
  /// **'not synced yet'**
  String get homeNotSyncedYet;

  /// No description provided for @homeAllSetTitle.
  ///
  /// In en, this message translates to:
  /// **'You\'re all set'**
  String get homeAllSetTitle;

  /// No description provided for @homeAllSetDetail.
  ///
  /// In en, this message translates to:
  /// **'Every policy check passed. Nothing needs you today.'**
  String get homeAllSetDetail;

  /// No description provided for @homeNeedsYouTitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 thing needs you} other{{count} things need you}}'**
  String homeNeedsYouTitle(int count);

  /// No description provided for @homeNeedsYouDetail.
  ///
  /// In en, this message translates to:
  /// **'Sort these out to stay compliant'**
  String get homeNeedsYouDetail;

  /// No description provided for @homeProtectedSince.
  ///
  /// In en, this message translates to:
  /// **'Protected since'**
  String get homeProtectedSince;

  /// No description provided for @homeSectionNeedsYou.
  ///
  /// In en, this message translates to:
  /// **'Needs you'**
  String get homeSectionNeedsYou;

  /// No description provided for @homeSectionShortcuts.
  ///
  /// In en, this message translates to:
  /// **'Shortcuts'**
  String get homeSectionShortcuts;

  /// No description provided for @homeSectionWorkApps.
  ///
  /// In en, this message translates to:
  /// **'Work apps'**
  String get homeSectionWorkApps;

  /// No description provided for @homeBrowse.
  ///
  /// In en, this message translates to:
  /// **'Browse'**
  String get homeBrowse;

  /// No description provided for @homeReviewAll.
  ///
  /// In en, this message translates to:
  /// **'Review all'**
  String get homeReviewAll;

  /// No description provided for @homeNoManagedApps.
  ///
  /// In en, this message translates to:
  /// **'No managed apps available'**
  String get homeNoManagedApps;

  /// No description provided for @homeAppFallbackName.
  ///
  /// In en, this message translates to:
  /// **'App'**
  String get homeAppFallbackName;

  /// No description provided for @homeActionPolicyFallbackTitle.
  ///
  /// In en, this message translates to:
  /// **'A policy setting needs attention'**
  String get homeActionPolicyFallbackTitle;

  /// No description provided for @homeActionPolicyFallbackDetail.
  ///
  /// In en, this message translates to:
  /// **'Doesn\'t match your organization\'s policy'**
  String get homeActionPolicyFallbackDetail;

  /// No description provided for @homeActionStorageTitle.
  ///
  /// In en, this message translates to:
  /// **'Free up some storage'**
  String get homeActionStorageTitle;

  /// No description provided for @homeActionStorageDetail.
  ///
  /// In en, this message translates to:
  /// **'{percent}% of storage is in use'**
  String homeActionStorageDetail(int percent);

  /// No description provided for @homeActionBatteryTitle.
  ///
  /// In en, this message translates to:
  /// **'Charge your device'**
  String get homeActionBatteryTitle;

  /// No description provided for @homeActionBatteryDetail.
  ///
  /// In en, this message translates to:
  /// **'Battery is low at {level}%'**
  String homeActionBatteryDetail(int level);

  /// No description provided for @homeActionOfflineTitle.
  ///
  /// In en, this message translates to:
  /// **'Showing saved data'**
  String get homeActionOfflineTitle;

  /// No description provided for @homeActionOfflineDetail.
  ///
  /// In en, this message translates to:
  /// **'Last updated {ago}. Pull down to refresh'**
  String homeActionOfflineDetail(String ago);

  /// No description provided for @homeActionSpoofBlockedTitle.
  ///
  /// In en, this message translates to:
  /// **'Location is being faked'**
  String get homeActionSpoofBlockedTitle;

  /// No description provided for @homeActionSpoofBlockedDetail.
  ///
  /// In en, this message translates to:
  /// **'Readings are refused until the faking software is removed'**
  String get homeActionSpoofBlockedDetail;

  /// No description provided for @homeActionSpoofRiskTitle.
  ///
  /// In en, this message translates to:
  /// **'Location-faking app installed'**
  String get homeActionSpoofRiskTitle;

  /// No description provided for @homeActionSpoofRiskDetail.
  ///
  /// In en, this message translates to:
  /// **'Remove it so your location stays trusted'**
  String get homeActionSpoofRiskDetail;

  /// No description provided for @homeShortcutDevice.
  ///
  /// In en, this message translates to:
  /// **'Device report'**
  String get homeShortcutDevice;

  /// No description provided for @homeShortcutPolicy.
  ///
  /// In en, this message translates to:
  /// **'Security policy'**
  String get homeShortcutPolicy;

  /// No description provided for @homeShortcutLocation.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get homeShortcutLocation;

  /// No description provided for @homeShortcutSupport.
  ///
  /// In en, this message translates to:
  /// **'Get help'**
  String get homeShortcutSupport;

  /// No description provided for @deviceScreenTitle.
  ///
  /// In en, this message translates to:
  /// **'Device'**
  String get deviceScreenTitle;

  /// No description provided for @deviceErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Could not load device info'**
  String get deviceErrorTitle;

  /// No description provided for @deviceEyebrowManaged.
  ///
  /// In en, this message translates to:
  /// **'Managed device'**
  String get deviceEyebrowManaged;

  /// No description provided for @sectionReports.
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get sectionReports;

  /// No description provided for @sectionDetails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get sectionDetails;

  /// No description provided for @sectionTools.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get sectionTools;

  /// No description provided for @rowDeviceSummaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Device summary'**
  String get rowDeviceSummaryTitle;

  /// No description provided for @rowDeviceSummarySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Full hardware, OS & compliance report'**
  String get rowDeviceSummarySubtitle;

  /// No description provided for @rowManagementProfileTitle.
  ///
  /// In en, this message translates to:
  /// **'Management profile'**
  String get rowManagementProfileTitle;

  /// No description provided for @rowManagementProfileSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Policies, apps & restrictions from IT'**
  String get rowManagementProfileSubtitle;

  /// No description provided for @rowGeotrackingTitle.
  ///
  /// In en, this message translates to:
  /// **'Geotracking'**
  String get rowGeotrackingTitle;

  /// No description provided for @rowGeotrackingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Verify real-time coordinates'**
  String get rowGeotrackingSubtitle;

  /// No description provided for @rowComplianceTitle.
  ///
  /// In en, this message translates to:
  /// **'Compliance'**
  String get rowComplianceTitle;

  /// No description provided for @rowComplianceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Checks against your policy'**
  String get rowComplianceSubtitle;

  /// No description provided for @rowEmmConfigTitle.
  ///
  /// In en, this message translates to:
  /// **'EMM config'**
  String get rowEmmConfigTitle;

  /// No description provided for @rowEmmConfigSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Inspect corporate restrictions'**
  String get rowEmmConfigSubtitle;

  /// No description provided for @deviceSummaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Device summary'**
  String get deviceSummaryTitle;

  /// No description provided for @deviceSummaryErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Could not load device summary'**
  String get deviceSummaryErrorTitle;

  /// No description provided for @deviceSummaryEyebrow.
  ///
  /// In en, this message translates to:
  /// **'Device report'**
  String get deviceSummaryEyebrow;

  /// No description provided for @sectionIdentity.
  ///
  /// In en, this message translates to:
  /// **'Identity'**
  String get sectionIdentity;

  /// No description provided for @sectionEnrollment.
  ///
  /// In en, this message translates to:
  /// **'Enrollment'**
  String get sectionEnrollment;

  /// No description provided for @sectionSoftware.
  ///
  /// In en, this message translates to:
  /// **'Software'**
  String get sectionSoftware;

  /// No description provided for @sectionNetwork.
  ///
  /// In en, this message translates to:
  /// **'Network'**
  String get sectionNetwork;

  /// No description provided for @sectionDisplay.
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get sectionDisplay;

  /// No description provided for @sectionComplianceNotes.
  ///
  /// In en, this message translates to:
  /// **'Compliance notes'**
  String get sectionComplianceNotes;

  /// No description provided for @sectionSim.
  ///
  /// In en, this message translates to:
  /// **'SIM · {carrier}'**
  String sectionSim(String carrier);

  /// No description provided for @specSerial.
  ///
  /// In en, this message translates to:
  /// **'Serial'**
  String get specSerial;

  /// No description provided for @specDeviceId.
  ///
  /// In en, this message translates to:
  /// **'Device ID'**
  String get specDeviceId;

  /// No description provided for @specProduct.
  ///
  /// In en, this message translates to:
  /// **'Product'**
  String get specProduct;

  /// No description provided for @specFormFactor.
  ///
  /// In en, this message translates to:
  /// **'Form factor'**
  String get specFormFactor;

  /// No description provided for @specEnrolled.
  ///
  /// In en, this message translates to:
  /// **'Enrolled'**
  String get specEnrolled;

  /// No description provided for @specOwnership.
  ///
  /// In en, this message translates to:
  /// **'Ownership'**
  String get specOwnership;

  /// No description provided for @specManagement.
  ///
  /// In en, this message translates to:
  /// **'Management'**
  String get specManagement;

  /// No description provided for @specManagementProfileOwnerHint.
  ///
  /// In en, this message translates to:
  /// **'Your organization manages a work profile on this device, not the whole device.'**
  String get specManagementProfileOwnerHint;

  /// No description provided for @specManagementDeviceOwnerHint.
  ///
  /// In en, this message translates to:
  /// **'Your organization manages this entire device.'**
  String get specManagementDeviceOwnerHint;

  /// No description provided for @specPolicy.
  ///
  /// In en, this message translates to:
  /// **'Policy'**
  String get specPolicy;

  /// No description provided for @specOperator.
  ///
  /// In en, this message translates to:
  /// **'Operator'**
  String get specOperator;

  /// No description provided for @specImei.
  ///
  /// In en, this message translates to:
  /// **'IMEI'**
  String get specImei;

  /// No description provided for @specBuild.
  ///
  /// In en, this message translates to:
  /// **'Build'**
  String get specBuild;

  /// No description provided for @specSecurityPatch.
  ///
  /// In en, this message translates to:
  /// **'Security patch'**
  String get specSecurityPatch;

  /// No description provided for @specSystemUpdate.
  ///
  /// In en, this message translates to:
  /// **'System update'**
  String get specSystemUpdate;

  /// No description provided for @specPolicyApp.
  ///
  /// In en, this message translates to:
  /// **'Policy app'**
  String get specPolicyApp;

  /// No description provided for @specBootloader.
  ///
  /// In en, this message translates to:
  /// **'Bootloader'**
  String get specBootloader;

  /// No description provided for @specKernel.
  ///
  /// In en, this message translates to:
  /// **'Kernel'**
  String get specKernel;

  /// No description provided for @specLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get specLanguage;

  /// No description provided for @specWifiMac.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi MAC'**
  String get specWifiMac;

  /// No description provided for @specActivation.
  ///
  /// In en, this message translates to:
  /// **'Activation'**
  String get specActivation;

  /// No description provided for @specConfig.
  ///
  /// In en, this message translates to:
  /// **'Config'**
  String get specConfig;

  /// No description provided for @specIccid.
  ///
  /// In en, this message translates to:
  /// **'ICCID'**
  String get specIccid;

  /// No description provided for @specResolution.
  ///
  /// In en, this message translates to:
  /// **'Resolution'**
  String get specResolution;

  /// No description provided for @specRefreshRate.
  ///
  /// In en, this message translates to:
  /// **'Refresh rate'**
  String get specRefreshRate;

  /// No description provided for @specDensity.
  ///
  /// In en, this message translates to:
  /// **'Density'**
  String get specDensity;

  /// No description provided for @specState.
  ///
  /// In en, this message translates to:
  /// **'State'**
  String get specState;

  /// No description provided for @specVersion.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get specVersion;

  /// No description provided for @specSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get specSize;

  /// No description provided for @specPackage.
  ///
  /// In en, this message translates to:
  /// **'Package'**
  String get specPackage;

  /// No description provided for @specSetting.
  ///
  /// In en, this message translates to:
  /// **'Setting'**
  String get specSetting;

  /// No description provided for @unitHz.
  ///
  /// In en, this message translates to:
  /// **'{value} Hz'**
  String unitHz(String value);

  /// No description provided for @unitDpi.
  ///
  /// In en, this message translates to:
  /// **'{value} dpi'**
  String unitDpi(String value);

  /// No description provided for @complianceTitle.
  ///
  /// In en, this message translates to:
  /// **'Compliance'**
  String get complianceTitle;

  /// No description provided for @complianceErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Could not load compliance'**
  String get complianceErrorTitle;

  /// No description provided for @complianceDetailsCount.
  ///
  /// In en, this message translates to:
  /// **'Details · {count}'**
  String complianceDetailsCount(int count);

  /// No description provided for @complianceNoIssuesTitle.
  ///
  /// In en, this message translates to:
  /// **'No compliance issues'**
  String get complianceNoIssuesTitle;

  /// No description provided for @complianceNoIssuesBody.
  ///
  /// In en, this message translates to:
  /// **'This device meets every policy requirement.'**
  String get complianceNoIssuesBody;

  /// No description provided for @appsTitle.
  ///
  /// In en, this message translates to:
  /// **'Apps'**
  String get appsTitle;

  /// No description provided for @appsErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Could not load apps'**
  String get appsErrorTitle;

  /// No description provided for @appsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No applications'**
  String get appsEmptyTitle;

  /// No description provided for @appsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Applications installed on this device will appear here.'**
  String get appsEmptyBody;

  /// No description provided for @appsEyebrowInstalled.
  ///
  /// In en, this message translates to:
  /// **'Installed apps'**
  String get appsEyebrowInstalled;

  /// No description provided for @appsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 application} other{{count} applications}}'**
  String appsCount(int count);

  /// No description provided for @appsReportedByDevice.
  ///
  /// In en, this message translates to:
  /// **'Reported by this device'**
  String get appsReportedByDevice;

  /// No description provided for @appsSectionWork.
  ///
  /// In en, this message translates to:
  /// **'Work apps · {count}'**
  String appsSectionWork(int count);

  /// No description provided for @appsWorkCaption.
  ///
  /// In en, this message translates to:
  /// **'Pushed by your organisation\'s profile. Tap an app to install or open it.'**
  String get appsWorkCaption;

  /// No description provided for @appsSectionUnsynced.
  ///
  /// In en, this message translates to:
  /// **'Not synced · {count}'**
  String appsSectionUnsynced(int count);

  /// No description provided for @appsUnsyncedCaption.
  ///
  /// In en, this message translates to:
  /// **'On this device, not yet in the console inventory.'**
  String get appsUnsyncedCaption;

  /// No description provided for @appsSectionAll.
  ///
  /// In en, this message translates to:
  /// **'All apps · {count}'**
  String appsSectionAll(int count);

  /// No description provided for @appsSystemShow.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Show 1 system app} other{Show {count} system apps}}'**
  String appsSystemShow(int count);

  /// No description provided for @appsSystemHide.
  ///
  /// In en, this message translates to:
  /// **'Hide system apps'**
  String get appsSystemHide;

  /// No description provided for @appsTagNotSynced.
  ///
  /// In en, this message translates to:
  /// **'Not synced'**
  String get appsTagNotSynced;

  /// No description provided for @appsTagNotOnDevice.
  ///
  /// In en, this message translates to:
  /// **'Not on device'**
  String get appsTagNotOnDevice;

  /// No description provided for @appsTagSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get appsTagSystem;

  /// No description provided for @appsTagDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get appsTagDisabled;

  /// No description provided for @appsActionInstall.
  ///
  /// In en, this message translates to:
  /// **'Install'**
  String get appsActionInstall;

  /// No description provided for @appsActionOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get appsActionOpen;

  /// No description provided for @appsStoreUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No app store is available on this device.'**
  String get appsStoreUnavailable;

  /// No description provided for @appsOpenUnavailable.
  ///
  /// In en, this message translates to:
  /// **'{app} cannot be opened from here.'**
  String appsOpenUnavailable(String app);

  /// No description provided for @appStateInstalled.
  ///
  /// In en, this message translates to:
  /// **'Installed'**
  String get appStateInstalled;

  /// No description provided for @appStateRemoved.
  ///
  /// In en, this message translates to:
  /// **'Removed'**
  String get appStateRemoved;

  /// No description provided for @appStateInstalling.
  ///
  /// In en, this message translates to:
  /// **'Installing'**
  String get appStateInstalling;

  /// No description provided for @appStateAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get appStateAvailable;

  /// No description provided for @appStateUpdateAvailable.
  ///
  /// In en, this message translates to:
  /// **'Update available'**
  String get appStateUpdateAvailable;

  /// No description provided for @appStateRequired.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get appStateRequired;

  /// No description provided for @appStateBlocked.
  ///
  /// In en, this message translates to:
  /// **'Blocked'**
  String get appStateBlocked;

  /// No description provided for @appStateInstallFailed.
  ///
  /// In en, this message translates to:
  /// **'Install failed'**
  String get appStateInstallFailed;

  /// No description provided for @appStateFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get appStateFailed;

  /// No description provided for @appDetailTitle.
  ///
  /// In en, this message translates to:
  /// **'App'**
  String get appDetailTitle;

  /// No description provided for @appNotFoundTitle.
  ///
  /// In en, this message translates to:
  /// **'App not found'**
  String get appNotFoundTitle;

  /// No description provided for @appNotFoundBody.
  ///
  /// In en, this message translates to:
  /// **'The app you tried to open no longer exists.'**
  String get appNotFoundBody;

  /// No description provided for @sectionPermissions.
  ///
  /// In en, this message translates to:
  /// **'Permissions'**
  String get sectionPermissions;

  /// No description provided for @messagesTitle.
  ///
  /// In en, this message translates to:
  /// **'Messages'**
  String get messagesTitle;

  /// No description provided for @messagesUnreadCount.
  ///
  /// In en, this message translates to:
  /// **'{count} new'**
  String messagesUnreadCount(int count);

  /// No description provided for @messagesEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No messages yet'**
  String get messagesEmptyTitle;

  /// No description provided for @messagesEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Announcements from IT will appear here.'**
  String get messagesEmptyBody;

  /// No description provided for @messagesSectionUnread.
  ///
  /// In en, this message translates to:
  /// **'Unread'**
  String get messagesSectionUnread;

  /// No description provided for @messagesSectionEarlier.
  ///
  /// In en, this message translates to:
  /// **'Earlier'**
  String get messagesSectionEarlier;

  /// No description provided for @messagesMarkRead.
  ///
  /// In en, this message translates to:
  /// **'Mark read'**
  String get messagesMarkRead;

  /// No description provided for @messagePriorityUrgent.
  ///
  /// In en, this message translates to:
  /// **'Urgent'**
  String get messagePriorityUrgent;

  /// No description provided for @messagePriorityImportant.
  ///
  /// In en, this message translates to:
  /// **'Important'**
  String get messagePriorityImportant;

  /// No description provided for @messageTitle.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get messageTitle;

  /// No description provided for @messageNotFoundTitle.
  ///
  /// In en, this message translates to:
  /// **'Message not found'**
  String get messageNotFoundTitle;

  /// No description provided for @messageNotFoundBody.
  ///
  /// In en, this message translates to:
  /// **'This message may have been removed.'**
  String get messageNotFoundBody;

  /// No description provided for @messageAcknowledge.
  ///
  /// In en, this message translates to:
  /// **'Acknowledge'**
  String get messageAcknowledge;

  /// No description provided for @messageAcknowledged.
  ///
  /// In en, this message translates to:
  /// **'Acknowledged'**
  String get messageAcknowledged;

  /// No description provided for @messageSemanticUnread.
  ///
  /// In en, this message translates to:
  /// **'Unread message from {sender}: {subject}'**
  String messageSemanticUnread(String sender, String subject);

  /// No description provided for @messageSemanticRead.
  ///
  /// In en, this message translates to:
  /// **'Read message from {sender}: {subject}'**
  String messageSemanticRead(String sender, String subject);

  /// No description provided for @supportTitle.
  ///
  /// In en, this message translates to:
  /// **'Support'**
  String get supportTitle;

  /// No description provided for @supportSectionContactIt.
  ///
  /// In en, this message translates to:
  /// **'Contact IT'**
  String get supportSectionContactIt;

  /// No description provided for @supportCallHelpdesk.
  ///
  /// In en, this message translates to:
  /// **'Call helpdesk'**
  String get supportCallHelpdesk;

  /// No description provided for @supportEmailIt.
  ///
  /// In en, this message translates to:
  /// **'Email IT'**
  String get supportEmailIt;

  /// No description provided for @supportSectionReportIssue.
  ///
  /// In en, this message translates to:
  /// **'Report an issue'**
  String get supportSectionReportIssue;

  /// No description provided for @supportSectionFaq.
  ///
  /// In en, this message translates to:
  /// **'FAQ'**
  String get supportSectionFaq;

  /// No description provided for @supportSectionAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get supportSectionAbout;

  /// No description provided for @supportFaqResetQuestion.
  ///
  /// In en, this message translates to:
  /// **'How do I reset my enrollment?'**
  String get supportFaqResetQuestion;

  /// No description provided for @supportFaqResetAnswer.
  ///
  /// In en, this message translates to:
  /// **'Contact IT. For security reasons you cannot reset enrollment yourself.'**
  String get supportFaqResetAnswer;

  /// No description provided for @supportFaqRequiredQuestion.
  ///
  /// In en, this message translates to:
  /// **'Why is an app marked Required?'**
  String get supportFaqRequiredQuestion;

  /// No description provided for @supportFaqRequiredAnswer.
  ///
  /// In en, this message translates to:
  /// **'Your administrator has configured this app as mandatory for your role.'**
  String get supportFaqRequiredAnswer;

  /// No description provided for @supportFaqDataQuestion.
  ///
  /// In en, this message translates to:
  /// **'What data does MDM collect?'**
  String get supportFaqDataQuestion;

  /// No description provided for @supportFaqDataAnswer.
  ///
  /// In en, this message translates to:
  /// **'Device identifiers, compliance state, and list of managed apps. See the privacy policy for details.'**
  String get supportFaqDataAnswer;

  /// No description provided for @supportTermsOfService.
  ///
  /// In en, this message translates to:
  /// **'Terms of service'**
  String get supportTermsOfService;

  /// No description provided for @supportPrivacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get supportPrivacyPolicy;

  /// No description provided for @supportSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Thanks. IT will follow up shortly.'**
  String get supportSubmitted;

  /// No description provided for @supportCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get supportCategory;

  /// No description provided for @supportCategoryApp.
  ///
  /// In en, this message translates to:
  /// **'App issue'**
  String get supportCategoryApp;

  /// No description provided for @supportCategoryNetwork.
  ///
  /// In en, this message translates to:
  /// **'Network issue'**
  String get supportCategoryNetwork;

  /// No description provided for @supportCategoryDevice.
  ///
  /// In en, this message translates to:
  /// **'Device issue'**
  String get supportCategoryDevice;

  /// No description provided for @supportCategoryPolicy.
  ///
  /// In en, this message translates to:
  /// **'Policy question'**
  String get supportCategoryPolicy;

  /// No description provided for @supportCategoryOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get supportCategoryOther;

  /// No description provided for @supportDescribeLabel.
  ///
  /// In en, this message translates to:
  /// **'Describe the issue'**
  String get supportDescribeLabel;

  /// No description provided for @supportDescribeHint.
  ///
  /// In en, this message translates to:
  /// **'What happened and when?'**
  String get supportDescribeHint;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get settingsAccount;

  /// No description provided for @settingsAccountUnavailable.
  ///
  /// In en, this message translates to:
  /// **'User details not available'**
  String get settingsAccountUnavailable;

  /// Screen-reader label for the Settings account card once it becomes a button to the full record.
  ///
  /// In en, this message translates to:
  /// **'Open account details'**
  String get settingsAccountOpen;

  /// No description provided for @accountTitle.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get accountTitle;

  /// No description provided for @accountEyebrow.
  ///
  /// In en, this message translates to:
  /// **'Account holder'**
  String get accountEyebrow;

  /// No description provided for @accountErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Could not load account details'**
  String get accountErrorTitle;

  /// Stands in as the account's title when the console record carries no name, username or email at all.
  ///
  /// In en, this message translates to:
  /// **'Managed user'**
  String get accountFallbackName;

  /// No description provided for @accountSectionIdentity.
  ///
  /// In en, this message translates to:
  /// **'Identity'**
  String get accountSectionIdentity;

  /// No description provided for @accountSectionContact.
  ///
  /// In en, this message translates to:
  /// **'Contact'**
  String get accountSectionContact;

  /// No description provided for @accountSectionStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get accountSectionStatus;

  /// No description provided for @accountSpecUsername.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get accountSpecUsername;

  /// No description provided for @accountSpecFirstName.
  ///
  /// In en, this message translates to:
  /// **'First name'**
  String get accountSpecFirstName;

  /// No description provided for @accountSpecLastName.
  ///
  /// In en, this message translates to:
  /// **'Last name'**
  String get accountSpecLastName;

  /// No description provided for @accountSpecEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get accountSpecEmail;

  /// No description provided for @accountSpecEmailVerified.
  ///
  /// In en, this message translates to:
  /// **'Email verified'**
  String get accountSpecEmailVerified;

  /// No description provided for @accountSpecSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign-in'**
  String get accountSpecSignIn;

  /// No description provided for @accountValueVerified.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get accountValueVerified;

  /// No description provided for @accountValueNotVerified.
  ///
  /// In en, this message translates to:
  /// **'Not verified'**
  String get accountValueNotVerified;

  /// No description provided for @accountValueEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get accountValueEnabled;

  /// No description provided for @accountValueDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get accountValueDisabled;

  /// No description provided for @accountDisabledTitle.
  ///
  /// In en, this message translates to:
  /// **'This account is disabled'**
  String get accountDisabledTitle;

  /// Shown when the console reports enabled=false. Must say who can fix it and reassure that device management is unaffected.
  ///
  /// In en, this message translates to:
  /// **'Sign-in is blocked until your IT administrator re-enables it. The device stays managed either way.'**
  String get accountDisabledDetail;

  /// No description provided for @settingsSectionAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsSectionAppearance;

  /// No description provided for @settingsTheme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get settingsTheme;

  /// No description provided for @themeAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get themeAuto;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @settingsSectionLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsSectionLanguage;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageHindi.
  ///
  /// In en, this message translates to:
  /// **'हिन्दी'**
  String get languageHindi;

  /// No description provided for @settingsSectionNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get settingsSectionNotifications;

  /// No description provided for @notifAnnouncements.
  ///
  /// In en, this message translates to:
  /// **'Announcements'**
  String get notifAnnouncements;

  /// No description provided for @notifCompliance.
  ///
  /// In en, this message translates to:
  /// **'Compliance reminders'**
  String get notifCompliance;

  /// No description provided for @notifAppUpdates.
  ///
  /// In en, this message translates to:
  /// **'App update alerts'**
  String get notifAppUpdates;

  /// No description provided for @notifMaintenance.
  ///
  /// In en, this message translates to:
  /// **'Maintenance windows'**
  String get notifMaintenance;

  /// No description provided for @settingsSectionDataSync.
  ///
  /// In en, this message translates to:
  /// **'Data & Sync'**
  String get settingsSectionDataSync;

  /// No description provided for @settingsLastSynced.
  ///
  /// In en, this message translates to:
  /// **'Last synced'**
  String get settingsLastSynced;

  /// No description provided for @settingsSyncInterval.
  ///
  /// In en, this message translates to:
  /// **'Sync interval'**
  String get settingsSyncInterval;

  /// No description provided for @settingsSyncIntervalValue.
  ///
  /// In en, this message translates to:
  /// **'Cached data refreshes every {seconds}s'**
  String settingsSyncIntervalValue(int seconds);

  /// No description provided for @lastSyncedNever.
  ///
  /// In en, this message translates to:
  /// **'Never. No data fetched yet'**
  String get lastSyncedNever;

  /// No description provided for @lastSyncedJustNow.
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get lastSyncedJustNow;

  /// No description provided for @lastSyncedMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 min ago} other{{count} min ago}}'**
  String lastSyncedMinutes(int count);

  /// No description provided for @lastSyncedHours.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hr ago} other{{count} hr ago}}'**
  String lastSyncedHours(int count);

  /// No description provided for @lastSyncedDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day ago} other{{count} days ago}}'**
  String lastSyncedDays(int count);

  /// No description provided for @lastSyncedStamp.
  ///
  /// In en, this message translates to:
  /// **'{ago}  ·  {stamp}'**
  String lastSyncedStamp(String ago, String stamp);

  /// No description provided for @settingsSectionAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsSectionAbout;

  /// No description provided for @settingsAboutThisApp.
  ///
  /// In en, this message translates to:
  /// **'About this app'**
  String get settingsAboutThisApp;

  /// No description provided for @settingsAppVersion.
  ///
  /// In en, this message translates to:
  /// **'C-DOT MDM v1.0.0'**
  String get settingsAppVersion;

  /// No description provided for @settingsSecurityDebug.
  ///
  /// In en, this message translates to:
  /// **'Security debug'**
  String get settingsSecurityDebug;

  /// No description provided for @settingsSecurityDebugSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Keystore, DPoP & integrity (debug)'**
  String get settingsSecurityDebugSubtitle;

  /// No description provided for @settingsNetworkLogs.
  ///
  /// In en, this message translates to:
  /// **'Network logs'**
  String get settingsNetworkLogs;

  /// No description provided for @settingsNetworkLogsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Raw payloads & connection history'**
  String get settingsNetworkLogsSubtitle;

  /// No description provided for @settingsUnenroll.
  ///
  /// In en, this message translates to:
  /// **'UnEnroll'**
  String get settingsUnenroll;

  /// Confirmation dialog headline before the device record is deleted from the management console.
  ///
  /// In en, this message translates to:
  /// **'Unenroll this device?'**
  String get settingsUnenrollConfirmTitle;

  /// Confirmation dialog body. States what is lost and that the app offers no way back.
  ///
  /// In en, this message translates to:
  /// **'This device will be removed from your organisation\'s management console, along with the work profile and everything inside it. You can\'t undo this from the app.'**
  String get settingsUnenrollConfirmBody;

  /// Headline shown when the unenroll request failed and the device is still managed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t unenroll'**
  String get settingsUnenrollFailedTitle;

  /// No description provided for @aboutTitle.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get aboutTitle;

  /// No description provided for @aboutVersion.
  ///
  /// In en, this message translates to:
  /// **'Version 1.0.0 · build 1'**
  String get aboutVersion;

  /// No description provided for @aboutOpenSourceLicenses.
  ///
  /// In en, this message translates to:
  /// **'Open-source licenses'**
  String get aboutOpenSourceLicenses;

  /// No description provided for @locationTitle.
  ///
  /// In en, this message translates to:
  /// **'Geotracking Diagnostics'**
  String get locationTitle;

  /// No description provided for @locationPermissionRequiredTitle.
  ///
  /// In en, this message translates to:
  /// **'Location Access Required'**
  String get locationPermissionRequiredTitle;

  /// No description provided for @locationPermissionRequiredBody.
  ///
  /// In en, this message translates to:
  /// **'CDOT MDM uses location signals to ensure compliance and corporate resource protection.'**
  String get locationPermissionRequiredBody;

  /// No description provided for @locationPermissionRequiredAction.
  ///
  /// In en, this message translates to:
  /// **'Enable Location'**
  String get locationPermissionRequiredAction;

  /// No description provided for @locationPermissionDeniedTitle.
  ///
  /// In en, this message translates to:
  /// **'Permission Denied'**
  String get locationPermissionDeniedTitle;

  /// No description provided for @locationPermissionDeniedBody.
  ///
  /// In en, this message translates to:
  /// **'Location access was denied. Please allow location permissions to use geotracking diagnostics.'**
  String get locationPermissionDeniedBody;

  /// No description provided for @locationPermissionDeniedAction.
  ///
  /// In en, this message translates to:
  /// **'Retry Permission Request'**
  String get locationPermissionDeniedAction;

  /// No description provided for @locationPermissionBlockedTitle.
  ///
  /// In en, this message translates to:
  /// **'Permission Blocked'**
  String get locationPermissionBlockedTitle;

  /// No description provided for @locationPermissionBlockedBody.
  ///
  /// In en, this message translates to:
  /// **'Location permission is blocked permanently. Please enable it in system app settings.'**
  String get locationPermissionBlockedBody;

  /// No description provided for @locationPermissionBlockedAction.
  ///
  /// In en, this message translates to:
  /// **'Open App Settings'**
  String get locationPermissionBlockedAction;

  /// No description provided for @locationServiceDisabledTitle.
  ///
  /// In en, this message translates to:
  /// **'GPS Service Disabled'**
  String get locationServiceDisabledTitle;

  /// No description provided for @locationServiceDisabledBody.
  ///
  /// In en, this message translates to:
  /// **'System location services are currently turned off. Please turn them on in your settings.'**
  String get locationServiceDisabledBody;

  /// No description provided for @locationServiceDisabledAction.
  ///
  /// In en, this message translates to:
  /// **'Enable Location Services'**
  String get locationServiceDisabledAction;

  /// No description provided for @locationSessionExpiredTitle.
  ///
  /// In en, this message translates to:
  /// **'Secure Session Expired'**
  String get locationSessionExpiredTitle;

  /// No description provided for @locationSessionExpiredBody.
  ///
  /// In en, this message translates to:
  /// **'Your short-lived DPoP-bound access token (2-minute lifetime) has expired on the EMM server. Re-authenticate to perform a fresh cryptographic handoff.'**
  String get locationSessionExpiredBody;

  /// No description provided for @locationSessionExpiredAction.
  ///
  /// In en, this message translates to:
  /// **'Authenticate & Re-Login'**
  String get locationSessionExpiredAction;

  /// No description provided for @locationFetchFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to acquire location: {error}'**
  String locationFetchFailed(String error);

  /// No description provided for @locationUnknownError.
  ///
  /// In en, this message translates to:
  /// **'Unknown error'**
  String get locationUnknownError;

  /// No description provided for @locationSectionCoordinates.
  ///
  /// In en, this message translates to:
  /// **'GPS Coordinates'**
  String get locationSectionCoordinates;

  /// No description provided for @locationLatitude.
  ///
  /// In en, this message translates to:
  /// **'Latitude'**
  String get locationLatitude;

  /// No description provided for @locationLongitude.
  ///
  /// In en, this message translates to:
  /// **'Longitude'**
  String get locationLongitude;

  /// No description provided for @locationAccuracy.
  ///
  /// In en, this message translates to:
  /// **'Accuracy'**
  String get locationAccuracy;

  /// No description provided for @locationSectionAltitudeSpeed.
  ///
  /// In en, this message translates to:
  /// **'Altitude & Speed'**
  String get locationSectionAltitudeSpeed;

  /// No description provided for @locationAltitude.
  ///
  /// In en, this message translates to:
  /// **'Altitude'**
  String get locationAltitude;

  /// No description provided for @locationSpeed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get locationSpeed;

  /// No description provided for @locationViewInMaps.
  ///
  /// In en, this message translates to:
  /// **'View in Maps'**
  String get locationViewInMaps;

  /// No description provided for @locationViewInMapsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Open these coordinates in your maps app'**
  String get locationViewInMapsSubtitle;

  /// No description provided for @locationSectionGeocoded.
  ///
  /// In en, this message translates to:
  /// **'Geocoded Address'**
  String get locationSectionGeocoded;

  /// No description provided for @locationResolvedAddress.
  ///
  /// In en, this message translates to:
  /// **'Resolved Address'**
  String get locationResolvedAddress;

  /// No description provided for @locationMapsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Could not open a maps app.'**
  String get locationMapsUnavailable;

  /// No description provided for @locationMapsError.
  ///
  /// In en, this message translates to:
  /// **'Could not open maps: {error}'**
  String locationMapsError(String error);

  /// No description provided for @locationSpoofBlockedTitle.
  ///
  /// In en, this message translates to:
  /// **'Location reading refused'**
  String get locationSpoofBlockedTitle;

  /// No description provided for @locationSpoofBlockedBody.
  ///
  /// In en, this message translates to:
  /// **'This reading did not come from your device\'s GPS. It has been discarded and reported to your administrator. Remove any app that changes your location, turn off mock locations in developer options, then check again.'**
  String get locationSpoofBlockedBody;

  /// No description provided for @locationSpoofBlockedAction.
  ///
  /// In en, this message translates to:
  /// **'Open location settings'**
  String get locationSpoofBlockedAction;

  /// No description provided for @locationSpoofBlockedRetry.
  ///
  /// In en, this message translates to:
  /// **'Check again'**
  String get locationSpoofBlockedRetry;

  /// No description provided for @locationSpoofWarningTitle.
  ///
  /// In en, this message translates to:
  /// **'Location may be spoofed'**
  String get locationSpoofWarningTitle;

  /// No description provided for @locationSpoofWarningDetail.
  ///
  /// In en, this message translates to:
  /// **'Software that can fake this device\'s location was found. The reading below is still being reported, flagged for review.'**
  String get locationSpoofWarningDetail;

  /// No description provided for @locationSpoofSignalsHeader.
  ///
  /// In en, this message translates to:
  /// **'What triggered this'**
  String get locationSpoofSignalsHeader;

  /// No description provided for @locationSpoofSignalMockFlag.
  ///
  /// In en, this message translates to:
  /// **'Android reported this reading as a mock location'**
  String get locationSpoofSignalMockFlag;

  /// No description provided for @locationSpoofSignalMockApp.
  ///
  /// In en, this message translates to:
  /// **'An app is selected as the device\'s mock location provider'**
  String get locationSpoofSignalMockApp;

  /// No description provided for @locationSpoofSignalLegacySetting.
  ///
  /// In en, this message translates to:
  /// **'\"Allow mock locations\" is turned on'**
  String get locationSpoofSignalLegacySetting;

  /// No description provided for @locationSpoofSignalKnownApp.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{A known location-faking app is installed} other{{count} known location-faking apps are installed}}'**
  String locationSpoofSignalKnownApp(int count);

  /// No description provided for @locationSpoofSignalMockPermission.
  ///
  /// In en, this message translates to:
  /// **'An installed app holds the mock location permission'**
  String get locationSpoofSignalMockPermission;

  /// No description provided for @locationSpoofSignalAnomaly.
  ///
  /// In en, this message translates to:
  /// **'The sensor values do not look like a real GPS reading'**
  String get locationSpoofSignalAnomaly;

  /// No description provided for @locationSpoofSignalJump.
  ///
  /// In en, this message translates to:
  /// **'The device appeared to move at {speed} km/h between readings'**
  String locationSpoofSignalJump(String speed);

  /// No description provided for @locationSpoofSignalDeveloperOptions.
  ///
  /// In en, this message translates to:
  /// **'Developer options are enabled'**
  String get locationSpoofSignalDeveloperOptions;

  /// No description provided for @unitMeters.
  ///
  /// In en, this message translates to:
  /// **'{value} meters'**
  String unitMeters(String value);

  /// No description provided for @unitMetersPerSecond.
  ///
  /// In en, this message translates to:
  /// **'{value} m/s'**
  String unitMetersPerSecond(String value);

  /// No description provided for @enrollTitle.
  ///
  /// In en, this message translates to:
  /// **'Enroll your device'**
  String get enrollTitle;

  /// No description provided for @enrollSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose how you want to connect to your organization.'**
  String get enrollSubtitle;

  /// No description provided for @enrollQrTitle.
  ///
  /// In en, this message translates to:
  /// **'Scan QR code'**
  String get enrollQrTitle;

  /// No description provided for @enrollQrBody.
  ///
  /// In en, this message translates to:
  /// **'Point the camera at the QR code provided by IT.'**
  String get enrollQrBody;

  /// No description provided for @enrollQrBadge.
  ///
  /// In en, this message translates to:
  /// **'Recommended'**
  String get enrollQrBadge;

  /// No description provided for @enrollUrlOptionTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter code manually'**
  String get enrollUrlOptionTitle;

  /// No description provided for @enrollUrlOptionBody.
  ///
  /// In en, this message translates to:
  /// **'Type the enrollment link or token sent to you by IT.'**
  String get enrollUrlOptionBody;

  /// No description provided for @enrollSkipDebug.
  ///
  /// In en, this message translates to:
  /// **'Skip enrollment (debug)'**
  String get enrollSkipDebug;

  /// No description provided for @enrollSkipDebugSemantic.
  ///
  /// In en, this message translates to:
  /// **'Skip enrollment, debug only'**
  String get enrollSkipDebugSemantic;

  /// No description provided for @enrollUrlHeading.
  ///
  /// In en, this message translates to:
  /// **'Enter enrollment details'**
  String get enrollUrlHeading;

  /// No description provided for @enrollUrlBody.
  ///
  /// In en, this message translates to:
  /// **'Paste the enrollment link or token your IT team sent you. We\'ll hand it to Android to set up your secure work profile.'**
  String get enrollUrlBody;

  /// No description provided for @enrollUrlLabel.
  ///
  /// In en, this message translates to:
  /// **'Enrollment link or token'**
  String get enrollUrlLabel;

  /// No description provided for @enrollUrlHint.
  ///
  /// In en, this message translates to:
  /// **'https://enterprise.google.com/android/enroll?et=…'**
  String get enrollUrlHint;

  /// No description provided for @enrollUrlStart.
  ///
  /// In en, this message translates to:
  /// **'Start enrollment'**
  String get enrollUrlStart;

  /// No description provided for @enrollUrlErrorEmpty.
  ///
  /// In en, this message translates to:
  /// **'Enter the enrollment link or token provided by IT.'**
  String get enrollUrlErrorEmpty;

  /// No description provided for @enrollUrlErrorInvalid.
  ///
  /// In en, this message translates to:
  /// **'That doesn\'t look like an enrollment link or token. Check the details IT sent you.'**
  String get enrollUrlErrorInvalid;

  /// No description provided for @qrScanHint.
  ///
  /// In en, this message translates to:
  /// **'Point your camera at the QR code provided by IT.'**
  String get qrScanHint;

  /// No description provided for @qrScanNotEnrollment.
  ///
  /// In en, this message translates to:
  /// **'That code isn\'t a device enrollment. Point the camera at the QR code IT sent you.'**
  String get qrScanNotEnrollment;

  /// No description provided for @qrPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Camera permission is required to scan the QR code. Enable it in Settings and try again.'**
  String get qrPermissionDenied;

  /// No description provided for @qrCameraUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unable to start the camera.'**
  String get qrCameraUnavailable;

  /// No description provided for @handoffHeading.
  ///
  /// In en, this message translates to:
  /// **'Finish enrollment in Android'**
  String get handoffHeading;

  /// No description provided for @handoffBody.
  ///
  /// In en, this message translates to:
  /// **'We handed your enrollment code to Android, which will create your secure work profile and set up Android Device Policy.'**
  String get handoffBody;

  /// No description provided for @handoffStep1.
  ///
  /// In en, this message translates to:
  /// **'Follow the on-screen Android setup to create the work profile.'**
  String get handoffStep1;

  /// No description provided for @handoffStep2.
  ///
  /// In en, this message translates to:
  /// **'The managed app reinstalls automatically inside the work profile.'**
  String get handoffStep2;

  /// No description provided for @handoffStep3.
  ///
  /// In en, this message translates to:
  /// **'Open the app from your work profile. It enrols and signs you in automatically.'**
  String get handoffStep3;

  /// No description provided for @handoffOpenSetup.
  ///
  /// In en, this message translates to:
  /// **'Open Android setup'**
  String get handoffOpenSetup;

  /// No description provided for @handoffOpening.
  ///
  /// In en, this message translates to:
  /// **'Opening…'**
  String get handoffOpening;

  /// No description provided for @handoffScannedTitle.
  ///
  /// In en, this message translates to:
  /// **'Enrollment details'**
  String get handoffScannedTitle;

  /// No description provided for @handoffTokenLabel.
  ///
  /// In en, this message translates to:
  /// **'Enrollment token'**
  String get handoffTokenLabel;

  /// No description provided for @handoffWifiLabel.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi network'**
  String get handoffWifiLabel;

  /// No description provided for @handoffChooseAnother.
  ///
  /// In en, this message translates to:
  /// **'Choose another method'**
  String get handoffChooseAnother;

  /// No description provided for @handoffErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Could not start enrollment'**
  String get handoffErrorTitle;

  /// No description provided for @handoffInvalidQr.
  ///
  /// In en, this message translates to:
  /// **'This isn\'t a work profile enrollment. Ask IT for the enrollment QR code, link or token.'**
  String get handoffInvalidQr;

  /// No description provided for @handoffCouldNotOpen.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the Android enrollment flow. Make sure Android Device Policy is available, then try again.'**
  String get handoffCouldNotOpen;

  /// No description provided for @handoffFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to start enrollment: {error}'**
  String handoffFailed(String error);

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'Management profile'**
  String get profileTitle;

  /// No description provided for @profileErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Could not load profile'**
  String get profileErrorTitle;

  /// No description provided for @profileFallbackName.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profileFallbackName;

  /// No description provided for @profileManagedByOrg.
  ///
  /// In en, this message translates to:
  /// **'Managed by your organization'**
  String get profileManagedByOrg;

  /// No description provided for @profileManagedByOrgWithMode.
  ///
  /// In en, this message translates to:
  /// **'{mode} · managed by your organization'**
  String profileManagedByOrgWithMode(String mode);

  /// No description provided for @profileDeviceCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 device} other{{count} devices}}'**
  String profileDeviceCount(int count);

  /// No description provided for @profileUpdatedOn.
  ///
  /// In en, this message translates to:
  /// **'updated {date}'**
  String profileUpdatedOn(String date);

  /// No description provided for @sectionSupport.
  ///
  /// In en, this message translates to:
  /// **'Support'**
  String get sectionSupport;

  /// No description provided for @sectionGeneralSettings.
  ///
  /// In en, this message translates to:
  /// **'General settings'**
  String get sectionGeneralSettings;

  /// No description provided for @sectionAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get sectionAppearance;

  /// No description provided for @sectionPasscode.
  ///
  /// In en, this message translates to:
  /// **'Passcode'**
  String get sectionPasscode;

  /// No description provided for @sectionManagedApps.
  ///
  /// In en, this message translates to:
  /// **'Managed apps · {count}'**
  String sectionManagedApps(int count);

  /// No description provided for @sectionRestrictions.
  ///
  /// In en, this message translates to:
  /// **'Restrictions'**
  String get sectionRestrictions;

  /// No description provided for @specAppPermissions.
  ///
  /// In en, this message translates to:
  /// **'App permissions'**
  String get specAppPermissions;

  /// No description provided for @specAppPermissionsHint.
  ///
  /// In en, this message translates to:
  /// **'Controls whether apps must ask before using things like your camera or location.'**
  String get specAppPermissionsHint;

  /// No description provided for @specScreenCapture.
  ///
  /// In en, this message translates to:
  /// **'Screen capture'**
  String get specScreenCapture;

  /// No description provided for @specSystemUpdates.
  ///
  /// In en, this message translates to:
  /// **'System updates'**
  String get specSystemUpdates;

  /// No description provided for @specUpdateWindow.
  ///
  /// In en, this message translates to:
  /// **'Update window'**
  String get specUpdateWindow;

  /// No description provided for @specFreezePeriods.
  ///
  /// In en, this message translates to:
  /// **'Freeze periods'**
  String get specFreezePeriods;

  /// No description provided for @specIconSize.
  ///
  /// In en, this message translates to:
  /// **'Icon size'**
  String get specIconSize;

  /// No description provided for @specOrientation.
  ///
  /// In en, this message translates to:
  /// **'Orientation'**
  String get specOrientation;

  /// No description provided for @specSignature.
  ///
  /// In en, this message translates to:
  /// **'Signature'**
  String get specSignature;

  /// No description provided for @specComplexity.
  ///
  /// In en, this message translates to:
  /// **'Complexity'**
  String get specComplexity;

  /// No description provided for @specStrongAuthTimeout.
  ///
  /// In en, this message translates to:
  /// **'Strong-auth timeout'**
  String get specStrongAuthTimeout;

  /// No description provided for @valueBlocked.
  ///
  /// In en, this message translates to:
  /// **'Blocked'**
  String get valueBlocked;

  /// No description provided for @valueAllowed.
  ///
  /// In en, this message translates to:
  /// **'Allowed'**
  String get valueAllowed;

  /// No description provided for @installTypeRequired.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get installTypeRequired;

  /// No description provided for @installTypeInstalled.
  ///
  /// In en, this message translates to:
  /// **'Installed'**
  String get installTypeInstalled;

  /// No description provided for @installTypeAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get installTypeAvailable;

  /// No description provided for @installTypeBlocked.
  ///
  /// In en, this message translates to:
  /// **'Blocked'**
  String get installTypeBlocked;

  /// No description provided for @launcherOrganization.
  ///
  /// In en, this message translates to:
  /// **'Organization'**
  String get launcherOrganization;

  /// No description provided for @launcherAdminExit.
  ///
  /// In en, this message translates to:
  /// **'Admin exit'**
  String get launcherAdminExit;

  /// No description provided for @launcherWebKioskPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Web kiosk placeholder. The native build will embed a WebView here.'**
  String get launcherWebKioskPlaceholder;

  /// No description provided for @launcherSingleAppMode.
  ///
  /// In en, this message translates to:
  /// **'Single-app mode'**
  String get launcherSingleAppMode;

  /// No description provided for @launcherDeviceLocked.
  ///
  /// In en, this message translates to:
  /// **'Device locked'**
  String get launcherDeviceLocked;

  /// No description provided for @launcherDeviceLockedWithOrg.
  ///
  /// In en, this message translates to:
  /// **'{organization} · device locked'**
  String launcherDeviceLockedWithOrg(String organization);

  /// No description provided for @launcherUnlocksWhenPolicyAllows.
  ///
  /// In en, this message translates to:
  /// **'Unlocks when policy allows'**
  String get launcherUnlocksWhenPolicyAllows;

  /// No description provided for @launcherUnlocksAt.
  ///
  /// In en, this message translates to:
  /// **'Unlocks at {time}'**
  String launcherUnlocksAt(String time);

  /// No description provided for @launcherNeedHelp.
  ///
  /// In en, this message translates to:
  /// **'Need help?'**
  String get launcherNeedHelp;

  /// No description provided for @launcherSingleAppPinnedTo.
  ///
  /// In en, this message translates to:
  /// **'This device is pinned to {app}. Contact IT if you need access to other apps.'**
  String launcherSingleAppPinnedTo(String app);

  /// No description provided for @launcherSingleAppFallback.
  ///
  /// In en, this message translates to:
  /// **'your pinned app'**
  String get launcherSingleAppFallback;

  /// No description provided for @launcherEnterPasscode.
  ///
  /// In en, this message translates to:
  /// **'Enter {length}-digit admin passcode'**
  String launcherEnterPasscode(int length);

  /// No description provided for @launcherNoAppsTitle.
  ///
  /// In en, this message translates to:
  /// **'No apps yet'**
  String get launcherNoAppsTitle;

  /// No description provided for @launcherNoAppsBody.
  ///
  /// In en, this message translates to:
  /// **'Your administrator has not assigned any apps.'**
  String get launcherNoAppsBody;

  /// No description provided for @launcherIncorrectPasscode.
  ///
  /// In en, this message translates to:
  /// **'Incorrect passcode'**
  String get launcherIncorrectPasscode;

  /// No description provided for @launcherTooManyAttempts.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Try again shortly'**
  String get launcherTooManyAttempts;

  /// No description provided for @launcherBatteryUnknown.
  ///
  /// In en, this message translates to:
  /// **'Battery level unknown'**
  String get launcherBatteryUnknown;

  /// No description provided for @launcherBatteryPercent.
  ///
  /// In en, this message translates to:
  /// **'Battery {percent} percent'**
  String launcherBatteryPercent(int percent);

  /// No description provided for @launcherWifiUnknown.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi status unknown'**
  String get launcherWifiUnknown;

  /// No description provided for @launcherWifiConnected.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi connected'**
  String get launcherWifiConnected;

  /// No description provided for @launcherWifiDisconnected.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi disconnected'**
  String get launcherWifiDisconnected;

  /// No description provided for @bgLocationRequiredTitle.
  ///
  /// In en, this message translates to:
  /// **'Location access is required'**
  String get bgLocationRequiredTitle;

  /// No description provided for @bgLocationRequiredBody.
  ///
  /// In en, this message translates to:
  /// **'This device reports its location to C-DoT device management. Choose \"Allow all the time\" so reporting continues when the app is closed.'**
  String get bgLocationRequiredBody;

  /// No description provided for @bgLocationGrantAction.
  ///
  /// In en, this message translates to:
  /// **'Allow location access'**
  String get bgLocationGrantAction;

  /// No description provided for @bgLocationPermanentlyDeniedBody.
  ///
  /// In en, this message translates to:
  /// **'Location access is turned off for this app. Open settings and set Location to \"Allow all the time\".'**
  String get bgLocationPermanentlyDeniedBody;

  /// No description provided for @bgLocationOpenAppSettings.
  ///
  /// In en, this message translates to:
  /// **'Open app settings'**
  String get bgLocationOpenAppSettings;

  /// No description provided for @bgLocationServicesOffTitle.
  ///
  /// In en, this message translates to:
  /// **'Location is switched off'**
  String get bgLocationServicesOffTitle;

  /// No description provided for @bgLocationServicesOffBody.
  ///
  /// In en, this message translates to:
  /// **'Turn on Location in your device settings so this device can report where it is.'**
  String get bgLocationServicesOffBody;

  /// No description provided for @bgLocationOpenLocationSettings.
  ///
  /// In en, this message translates to:
  /// **'Open location settings'**
  String get bgLocationOpenLocationSettings;

  /// No description provided for @bgLocationWhyFooter.
  ///
  /// In en, this message translates to:
  /// **'Your location is sent to your organisation\'s device management server. It is not shared with anyone else.'**
  String get bgLocationWhyFooter;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'hi'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'hi':
      return AppLocalizationsHi();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
