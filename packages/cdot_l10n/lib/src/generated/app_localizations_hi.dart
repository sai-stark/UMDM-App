// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class AppLocalizationsHi extends AppLocalizations {
  AppLocalizationsHi([String locale = 'hi']) : super(locale);

  @override
  String get appTitle => 'सी-डॉट UMDM';

  @override
  String get launcherTitle => 'सी-डॉट लॉन्चर';

  @override
  String get commonLoading => 'सामग्री लोड हो रही है';

  @override
  String get errorOfflineTitle => 'इंटरनेट कनेक्शन नहीं है';

  @override
  String get errorOfflineMessage =>
      'यह डिवाइस इंटरनेट से कनेक्ट नहीं है। वाई-फ़ाई या मोबाइल डेटा से कनेक्ट करें, फिर पुनः प्रयास करें।';

  @override
  String get errorTimeoutTitle => 'अनुरोध का समय समाप्त हुआ';

  @override
  String get errorTimeoutMessage =>
      'प्रबंधन सर्वर ने समय पर उत्तर नहीं दिया। अपना कनेक्शन जाँचें और फिर से कोशिश करें।';

  @override
  String get syncPendingTitle => 'सिंक जारी है';

  @override
  String get syncPendingMessage =>
      'यह डिवाइस प्रबंधन कंसोल के साथ अपना पहला सिंक पूरा कर रहा है। इसमें आमतौर पर लगभग एक मिनट लगता है। ऐप अपने आप जाँचता रहेगा, आपको कुछ करने की ज़रूरत नहीं है।';

  @override
  String get syncPendingSlowTitle => 'सिंक अब भी जारी है';

  @override
  String get syncPendingSlowMessage =>
      'पहले सिंक में सामान्य से अधिक समय लग रहा है। ऐप अब भी जाँच कर रहा है। यदि कुछ मिनटों में यह पूरा न हो, तो अपने आईटी प्रशासक से संपर्क करें।';

  @override
  String get actionCheckNow => 'अभी जाँचें';

  @override
  String get actionRetry => 'पुनः प्रयास करें';

  @override
  String get actionCancel => 'रद्द करें';

  @override
  String get actionContinue => 'जारी रखें';

  @override
  String get actionTryAgain => 'फिर से कोशिश करें';

  @override
  String get actionGoBack => 'वापस जाएँ';

  @override
  String get actionOpen => 'खोलें';

  @override
  String get actionInstall => 'इंस्टॉल करें';

  @override
  String get actionUpdate => 'अपडेट करें';

  @override
  String get actionSubmit => 'सबमिट करें';

  @override
  String get actionNew => 'नया';

  @override
  String get actionRefresh => 'रीफ़्रेश करें';

  @override
  String get actionDelete => 'मिटाएँ';

  @override
  String get valueUnknown => 'अज्ञात';

  @override
  String get valueNone => '—';

  @override
  String get navHome => 'होम';

  @override
  String get navApps => 'ऐप्स';

  @override
  String get navInbox => 'इनबॉक्स';

  @override
  String get navDevice => 'डिवाइस';

  @override
  String get navSettings => 'सेटिंग्स';

  @override
  String get postureSecureCompliant => 'सुरक्षित और अनुपालन में';

  @override
  String postureMeetsPolicyWith(String posture) {
    return 'नीति के अनुरूप · $posture सुरक्षा स्थिति';
  }

  @override
  String get postureMeetsEveryRequirement => 'हर नीति आवश्यकता पूरी करता है';

  @override
  String postureCompliantAdvisories(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'अनुपालन में · $count सलाह',
      one: 'अनुपालन में · 1 सलाह',
    );
    return '$_temp0';
  }

  @override
  String get postureMinorNotes =>
      'मामूली नीति टिप्पणियाँ, किसी कार्रवाई की ज़रूरत नहीं';

  @override
  String get postureMinorNotesBelow =>
      'नीचे मामूली नीति टिप्पणियाँ, किसी कार्रवाई की ज़रूरत नहीं';

  @override
  String get postureNotCompliant => 'अनुपालन में नहीं';

  @override
  String postureIssuesNeedAttention(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count समस्याओं पर ध्यान देना ज़रूरी है',
      one: '1 समस्या पर ध्यान देना ज़रूरी है',
    );
    return '$_temp0';
  }

  @override
  String get metricRam => 'रैम';

  @override
  String get metricStorage => 'स्टोरेज';

  @override
  String get metricBattery => 'बैटरी';

  @override
  String get metricCaptionUsed => 'उपयोग में';

  @override
  String get metricCaptionCharging => 'चार्ज हो रही है';

  @override
  String get metricCaptionOnBattery => 'बैटरी पर';

  @override
  String get metricCaptionChargingCapitalized => 'चार्ज हो रही है';

  @override
  String get metricCaptionOnBatteryCapitalized => 'बैटरी पर';

  @override
  String get deviceFallbackName => 'प्रबंधित डिवाइस';

  @override
  String get homeErrorTitle => 'आपका डिवाइस रिकॉर्ड नहीं मिल सका';

  @override
  String get homeGreetingMorning => 'सुप्रभात';

  @override
  String get homeGreetingAfternoon => 'नमस्कार';

  @override
  String get homeGreetingEvening => 'शुभ संध्या';

  @override
  String homeSyncedAgo(String ago) {
    return '$ago सिंक हुआ';
  }

  @override
  String get homeNotSyncedYet => 'अभी तक सिंक नहीं हुआ';

  @override
  String get homeAllSetTitle => 'सब कुछ ठीक है';

  @override
  String get homeAllSetDetail =>
      'हर नीति जाँच पास हुई। आज आपके लिए कुछ नहीं है।';

  @override
  String homeNeedsYouTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count चीज़ों पर ध्यान दें',
      one: '1 चीज़ पर ध्यान दें',
    );
    return '$_temp0';
  }

  @override
  String get homeNeedsYouDetail => 'अनुपालन बनाए रखने के लिए इन्हें ठीक करें';

  @override
  String get homeProtectedSince => 'सुरक्षित है';

  @override
  String get homeSectionNeedsYou => 'आपका ध्यान चाहिए';

  @override
  String get homeSectionShortcuts => 'शॉर्टकट';

  @override
  String get homeSectionWorkApps => 'कार्य ऐप्स';

  @override
  String get homeBrowse => 'ब्राउज़ करें';

  @override
  String get homeReviewAll => 'सभी देखें';

  @override
  String get homeNoManagedApps => 'कोई प्रबंधित ऐप उपलब्ध नहीं';

  @override
  String get homeAppFallbackName => 'ऐप';

  @override
  String get homeActionPolicyFallbackTitle => 'एक नीति सेटिंग पर ध्यान चाहिए';

  @override
  String get homeActionPolicyFallbackDetail =>
      'आपके संगठन की नीति से मेल नहीं खाती';

  @override
  String get homeActionStorageTitle => 'कुछ स्टोरेज खाली करें';

  @override
  String homeActionStorageDetail(int percent) {
    return '$percent% स्टोरेज इस्तेमाल में है';
  }

  @override
  String get homeActionBatteryTitle => 'डिवाइस चार्ज करें';

  @override
  String homeActionBatteryDetail(int level) {
    return 'बैटरी कम है, $level%';
  }

  @override
  String get homeActionOfflineTitle => 'सहेजा गया डेटा दिख रहा है';

  @override
  String homeActionOfflineDetail(String ago) {
    return 'अंतिम अपडेट $ago। रिफ़्रेश करने के लिए नीचे खींचें';
  }

  @override
  String get homeActionSpoofBlockedTitle => 'स्थान नकली बनाया जा रहा है';

  @override
  String get homeActionSpoofBlockedDetail =>
      'नकली बनाने वाला सॉफ़्टवेयर हटने तक रीडिंग अस्वीकृत रहेंगी';

  @override
  String get homeActionSpoofRiskTitle => 'स्थान नकली करने वाला ऐप इंस्टॉल है';

  @override
  String get homeActionSpoofRiskDetail =>
      'इसे हटाएँ ताकि आपका स्थान विश्वसनीय बना रहे';

  @override
  String get homeShortcutDevice => 'डिवाइस रिपोर्ट';

  @override
  String get homeShortcutPolicy => 'सुरक्षा नीति';

  @override
  String get homeShortcutLocation => 'स्थान';

  @override
  String get homeShortcutSupport => 'सहायता लें';

  @override
  String get deviceScreenTitle => 'डिवाइस';

  @override
  String get deviceErrorTitle => 'डिवाइस जानकारी लोड नहीं हो सकी';

  @override
  String get deviceEyebrowManaged => 'प्रबंधित डिवाइस';

  @override
  String get sectionReports => 'रिपोर्ट';

  @override
  String get sectionDetails => 'विवरण';

  @override
  String get sectionTools => 'टूल';

  @override
  String get rowDeviceSummaryTitle => 'डिवाइस सारांश';

  @override
  String get rowDeviceSummarySubtitle =>
      'पूरा हार्डवेयर, OS और अनुपालन रिपोर्ट';

  @override
  String get rowManagementProfileTitle => 'प्रबंधन प्रोफ़ाइल';

  @override
  String get rowManagementProfileSubtitle => 'IT से नीतियाँ, ऐप्स और प्रतिबंध';

  @override
  String get rowGeotrackingTitle => 'जियोट्रैकिंग';

  @override
  String get rowGeotrackingSubtitle => 'रीयल-टाइम निर्देशांक सत्यापित करें';

  @override
  String get rowComplianceTitle => 'अनुपालन';

  @override
  String get rowComplianceSubtitle => 'आपकी नीति के विरुद्ध जाँच';

  @override
  String get rowEmmConfigTitle => 'EMM कॉन्फ़िग';

  @override
  String get rowEmmConfigSubtitle => 'कॉर्पोरेट प्रतिबंध देखें';

  @override
  String get deviceSummaryTitle => 'डिवाइस सारांश';

  @override
  String get deviceSummaryErrorTitle => 'डिवाइस सारांश लोड नहीं हो सका';

  @override
  String get deviceSummaryEyebrow => 'डिवाइस रिपोर्ट';

  @override
  String get sectionIdentity => 'पहचान';

  @override
  String get sectionEnrollment => 'नामांकन';

  @override
  String get sectionSoftware => 'सॉफ़्टवेयर';

  @override
  String get sectionNetwork => 'नेटवर्क';

  @override
  String get sectionDisplay => 'डिस्प्ले';

  @override
  String get sectionComplianceNotes => 'अनुपालन टिप्पणियाँ';

  @override
  String sectionSim(String carrier) {
    return 'सिम · $carrier';
  }

  @override
  String get specSerial => 'सीरियल';

  @override
  String get specDeviceId => 'डिवाइस आईडी';

  @override
  String get specProduct => 'उत्पाद';

  @override
  String get specFormFactor => 'फ़ॉर्म फ़ैक्टर';

  @override
  String get specEnrolled => 'नामांकित';

  @override
  String get specOwnership => 'स्वामित्व';

  @override
  String get specManagement => 'प्रबंधन';

  @override
  String get specManagementProfileOwnerHint =>
      'आपका संगठन इस डिवाइस पर केवल एक वर्क प्रोफ़ाइल प्रबंधित करता है, पूरा डिवाइस नहीं।';

  @override
  String get specManagementDeviceOwnerHint =>
      'आपका संगठन इस पूरे डिवाइस को प्रबंधित करता है।';

  @override
  String get specPolicy => 'नीति';

  @override
  String get specOperator => 'ऑपरेटर';

  @override
  String get specImei => 'IMEI';

  @override
  String get specBuild => 'बिल्ड';

  @override
  String get specSecurityPatch => 'सुरक्षा पैच';

  @override
  String get specSystemUpdate => 'सिस्टम अपडेट';

  @override
  String get specPolicyApp => 'नीति ऐप';

  @override
  String get specBootloader => 'बूटलोडर';

  @override
  String get specKernel => 'कर्नेल';

  @override
  String get specLanguage => 'भाषा';

  @override
  String get specWifiMac => 'Wi-Fi MAC';

  @override
  String get specActivation => 'सक्रियण';

  @override
  String get specConfig => 'कॉन्फ़िग';

  @override
  String get specIccid => 'ICCID';

  @override
  String get specResolution => 'रिज़ॉल्यूशन';

  @override
  String get specRefreshRate => 'रीफ़्रेश दर';

  @override
  String get specDensity => 'घनत्व';

  @override
  String get specState => 'स्थिति';

  @override
  String get specVersion => 'संस्करण';

  @override
  String get specSize => 'आकार';

  @override
  String get specPackage => 'पैकेज';

  @override
  String get specSetting => 'सेटिंग';

  @override
  String unitHz(String value) {
    return '$value Hz';
  }

  @override
  String unitDpi(String value) {
    return '$value dpi';
  }

  @override
  String get complianceTitle => 'अनुपालन';

  @override
  String get complianceErrorTitle => 'अनुपालन लोड नहीं हो सका';

  @override
  String complianceDetailsCount(int count) {
    return 'विवरण · $count';
  }

  @override
  String get complianceNoIssuesTitle => 'कोई अनुपालन समस्या नहीं';

  @override
  String get complianceNoIssuesBody =>
      'यह डिवाइस हर नीति आवश्यकता पूरी करता है।';

  @override
  String get appsTitle => 'ऐप्स';

  @override
  String get appsErrorTitle => 'ऐप्स लोड नहीं हो सके';

  @override
  String get appsEmptyTitle => 'कोई एप्लिकेशन नहीं';

  @override
  String get appsEmptyBody =>
      'इस डिवाइस पर इंस्टॉल किए गए एप्लिकेशन यहाँ दिखेंगे।';

  @override
  String get appsEyebrowInstalled => 'इंस्टॉल किए गए ऐप्स';

  @override
  String appsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count एप्लिकेशन',
      one: '1 एप्लिकेशन',
    );
    return '$_temp0';
  }

  @override
  String get appsReportedByDevice => 'इस डिवाइस द्वारा रिपोर्ट किया गया';

  @override
  String appsSectionWork(int count) {
    return 'कार्य ऐप्स · $count';
  }

  @override
  String get appsWorkCaption =>
      'आपके संगठन की प्रोफ़ाइल द्वारा भेजे गए। इंस्टॉल करने या खोलने के लिए किसी ऐप पर टैप करें।';

  @override
  String appsSectionUnsynced(int count) {
    return 'सिंक नहीं · $count';
  }

  @override
  String get appsUnsyncedCaption =>
      'इस डिवाइस पर मौजूद, पर कंसोल सूची में अभी नहीं।';

  @override
  String appsSectionAll(int count) {
    return 'सभी ऐप्स · $count';
  }

  @override
  String appsSystemShow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count सिस्टम ऐप्स दिखाएँ',
      one: '1 सिस्टम ऐप दिखाएँ',
    );
    return '$_temp0';
  }

  @override
  String get appsSystemHide => 'सिस्टम ऐप्स छिपाएँ';

  @override
  String get appsTagNotSynced => 'सिंक नहीं';

  @override
  String get appsTagNotOnDevice => 'डिवाइस पर नहीं';

  @override
  String get appsTagSystem => 'सिस्टम';

  @override
  String get appsTagDisabled => 'निष्क्रिय';

  @override
  String get appsActionInstall => 'इंस्टॉल करें';

  @override
  String get appsActionOpen => 'खोलें';

  @override
  String get appsStoreUnavailable =>
      'इस डिवाइस पर कोई ऐप स्टोर उपलब्ध नहीं है।';

  @override
  String appsOpenUnavailable(String app) {
    return '$app को यहाँ से नहीं खोला जा सकता।';
  }

  @override
  String get appStateInstalled => 'इंस्टॉल';

  @override
  String get appStateRemoved => 'हटाया गया';

  @override
  String get appStateInstalling => 'इंस्टॉल हो रहा है';

  @override
  String get appStateAvailable => 'उपलब्ध';

  @override
  String get appStateUpdateAvailable => 'अपडेट उपलब्ध';

  @override
  String get appStateRequired => 'आवश्यक';

  @override
  String get appStateBlocked => 'अवरुद्ध';

  @override
  String get appStateInstallFailed => 'इंस्टॉल विफल';

  @override
  String get appStateFailed => 'विफल';

  @override
  String get appDetailTitle => 'ऐप';

  @override
  String get appNotFoundTitle => 'ऐप नहीं मिला';

  @override
  String get appNotFoundBody =>
      'आपने जो ऐप खोलने की कोशिश की वह अब मौजूद नहीं है।';

  @override
  String get sectionPermissions => 'अनुमतियाँ';

  @override
  String get messagesTitle => 'संदेश';

  @override
  String messagesUnreadCount(int count) {
    return '$count नए';
  }

  @override
  String get messagesEmptyTitle => 'अभी कोई संदेश नहीं';

  @override
  String get messagesEmptyBody => 'IT की घोषणाएँ यहाँ दिखेंगी।';

  @override
  String get messagesSectionUnread => 'अपठित';

  @override
  String get messagesSectionEarlier => 'पहले के';

  @override
  String get messagesMarkRead => 'पढ़ा हुआ चिह्नित करें';

  @override
  String get messagePriorityUrgent => 'अत्यावश्यक';

  @override
  String get messagePriorityImportant => 'महत्वपूर्ण';

  @override
  String get messageTitle => 'संदेश';

  @override
  String get messageNotFoundTitle => 'संदेश नहीं मिला';

  @override
  String get messageNotFoundBody => 'यह संदेश हटाया जा चुका हो सकता है।';

  @override
  String get messageAcknowledge => 'स्वीकार करें';

  @override
  String get messageAcknowledged => 'स्वीकार किया गया';

  @override
  String messageSemanticUnread(String sender, String subject) {
    return '$sender की ओर से अपठित संदेश: $subject';
  }

  @override
  String messageSemanticRead(String sender, String subject) {
    return '$sender की ओर से पढ़ा हुआ संदेश: $subject';
  }

  @override
  String get supportTitle => 'सहायता';

  @override
  String get supportSectionContactIt => 'IT से संपर्क करें';

  @override
  String get supportCallHelpdesk => 'हेल्पडेस्क को कॉल करें';

  @override
  String get supportEmailIt => 'IT को ईमेल करें';

  @override
  String get supportSectionReportIssue => 'समस्या दर्ज करें';

  @override
  String get supportSectionFaq => 'सामान्य प्रश्न';

  @override
  String get supportSectionAbout => 'परिचय';

  @override
  String get supportFaqResetQuestion => 'मैं अपना नामांकन रीसेट कैसे करूँ?';

  @override
  String get supportFaqResetAnswer =>
      'IT से संपर्क करें। सुरक्षा कारणों से आप स्वयं नामांकन रीसेट नहीं कर सकते।';

  @override
  String get supportFaqRequiredQuestion =>
      'किसी ऐप को \'आवश्यक\' क्यों चिह्नित किया गया है?';

  @override
  String get supportFaqRequiredAnswer =>
      'आपके व्यवस्थापक ने इस ऐप को आपकी भूमिका के लिए अनिवार्य बनाया है।';

  @override
  String get supportFaqDataQuestion => 'MDM कौन-सा डेटा एकत्र करता है?';

  @override
  String get supportFaqDataAnswer =>
      'डिवाइस पहचानकर्ता, अनुपालन स्थिति और प्रबंधित ऐप्स की सूची। विवरण के लिए गोपनीयता नीति देखें।';

  @override
  String get supportTermsOfService => 'सेवा की शर्तें';

  @override
  String get supportPrivacyPolicy => 'गोपनीयता नीति';

  @override
  String get supportSubmitted => 'धन्यवाद। IT जल्द ही संपर्क करेगा।';

  @override
  String get supportCategory => 'श्रेणी';

  @override
  String get supportCategoryApp => 'ऐप समस्या';

  @override
  String get supportCategoryNetwork => 'नेटवर्क समस्या';

  @override
  String get supportCategoryDevice => 'डिवाइस समस्या';

  @override
  String get supportCategoryPolicy => 'नीति संबंधी प्रश्न';

  @override
  String get supportCategoryOther => 'अन्य';

  @override
  String get supportDescribeLabel => 'समस्या का विवरण दें';

  @override
  String get supportDescribeHint => 'क्या हुआ और कब?';

  @override
  String get settingsTitle => 'सेटिंग्स';

  @override
  String get settingsAccount => 'खाता';

  @override
  String get settingsAccountUnavailable => 'उपयोगकर्ता विवरण उपलब्ध नहीं';

  @override
  String get settingsAccountOpen => 'खाता विवरण खोलें';

  @override
  String get accountTitle => 'खाता';

  @override
  String get accountEyebrow => 'खाताधारक';

  @override
  String get accountErrorTitle => 'खाता विवरण लोड नहीं हो सका';

  @override
  String get accountFallbackName => 'प्रबंधित उपयोगकर्ता';

  @override
  String get accountSectionIdentity => 'पहचान';

  @override
  String get accountSectionContact => 'संपर्क';

  @override
  String get accountSectionStatus => 'स्थिति';

  @override
  String get accountSpecUsername => 'उपयोगकर्ता नाम';

  @override
  String get accountSpecFirstName => 'पहला नाम';

  @override
  String get accountSpecLastName => 'अंतिम नाम';

  @override
  String get accountSpecEmail => 'ईमेल';

  @override
  String get accountSpecEmailVerified => 'ईमेल सत्यापित';

  @override
  String get accountSpecSignIn => 'साइन-इन';

  @override
  String get accountValueVerified => 'सत्यापित';

  @override
  String get accountValueNotVerified => 'सत्यापित नहीं';

  @override
  String get accountValueEnabled => 'सक्रिय';

  @override
  String get accountValueDisabled => 'निष्क्रिय';

  @override
  String get accountDisabledTitle => 'यह खाता निष्क्रिय है';

  @override
  String get accountDisabledDetail =>
      'जब तक आपके आईटी प्रशासक इसे फिर से सक्रिय नहीं करते, साइन-इन अवरुद्ध रहेगा। डिवाइस दोनों ही स्थिति में प्रबंधित रहता है।';

  @override
  String get settingsSectionAppearance => 'दिखावट';

  @override
  String get settingsTheme => 'थीम';

  @override
  String get themeAuto => 'स्वतः';

  @override
  String get themeLight => 'हल्की';

  @override
  String get themeDark => 'गहरी';

  @override
  String get settingsSectionLanguage => 'भाषा';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageHindi => 'हिन्दी';

  @override
  String get settingsSectionNotifications => 'सूचनाएँ';

  @override
  String get notifAnnouncements => 'घोषणाएँ';

  @override
  String get notifCompliance => 'अनुपालन अनुस्मारक';

  @override
  String get notifAppUpdates => 'ऐप अपडेट अलर्ट';

  @override
  String get notifMaintenance => 'रखरखाव अवधि';

  @override
  String get settingsSectionDataSync => 'डेटा और सिंक';

  @override
  String get settingsLastSynced => 'पिछली बार सिंक';

  @override
  String get settingsSyncInterval => 'सिंक अंतराल';

  @override
  String settingsSyncIntervalValue(int seconds) {
    return 'कैश डेटा हर $seconds सेकंड में रीफ़्रेश होता है';
  }

  @override
  String get lastSyncedNever => 'कभी नहीं। अभी तक कोई डेटा नहीं लिया गया';

  @override
  String get lastSyncedJustNow => 'अभी-अभी';

  @override
  String lastSyncedMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count मिनट पहले',
      one: '1 मिनट पहले',
    );
    return '$_temp0';
  }

  @override
  String lastSyncedHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count घंटे पहले',
      one: '1 घंटा पहले',
    );
    return '$_temp0';
  }

  @override
  String lastSyncedDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count दिन पहले',
      one: '1 दिन पहले',
    );
    return '$_temp0';
  }

  @override
  String lastSyncedStamp(String ago, String stamp) {
    return '$ago  ·  $stamp';
  }

  @override
  String get settingsSectionAbout => 'परिचय';

  @override
  String get settingsAboutThisApp => 'इस ऐप के बारे में';

  @override
  String get settingsAppVersion => 'सी-डॉट MDM v1.0.0';

  @override
  String get settingsSecurityDebug => 'सुरक्षा डिबग';

  @override
  String get settingsSecurityDebugSubtitle =>
      'कीस्टोर, DPoP और इंटिग्रिटी (डिबग)';

  @override
  String get settingsNetworkLogs => 'नेटवर्क लॉग';

  @override
  String get settingsNetworkLogsSubtitle => 'रॉ पेलोड और कनेक्शन इतिहास';

  @override
  String get settingsUnenroll => 'नामांकन रद्द करें';

  @override
  String get settingsUnenrollConfirmTitle => 'इस डिवाइस का नामांकन रद्द करें?';

  @override
  String get settingsUnenrollConfirmBody =>
      'यह डिवाइस आपके संगठन के प्रबंधन कंसोल से हटा दिया जाएगा, साथ ही वर्क प्रोफ़ाइल और उसमें मौजूद सब कुछ भी। ऐप से इसे वापस नहीं किया जा सकता।';

  @override
  String get settingsUnenrollFailedTitle => 'नामांकन रद्द नहीं हो सका';

  @override
  String get aboutTitle => 'परिचय';

  @override
  String get aboutVersion => 'संस्करण 1.0.0 · बिल्ड 1';

  @override
  String get aboutOpenSourceLicenses => 'ओपन-सोर्स लाइसेंस';

  @override
  String get locationTitle => 'जियोट्रैकिंग डायग्नोस्टिक्स';

  @override
  String get locationPermissionRequiredTitle => 'स्थान पहुँच आवश्यक';

  @override
  String get locationPermissionRequiredBody =>
      'सी-डॉट MDM अनुपालन और कॉर्पोरेट संसाधनों की सुरक्षा सुनिश्चित करने के लिए स्थान संकेतों का उपयोग करता है।';

  @override
  String get locationPermissionRequiredAction => 'स्थान सक्षम करें';

  @override
  String get locationPermissionDeniedTitle => 'अनुमति अस्वीकृत';

  @override
  String get locationPermissionDeniedBody =>
      'स्थान पहुँच अस्वीकार कर दी गई। जियोट्रैकिंग डायग्नोस्टिक्स के लिए कृपया स्थान अनुमति दें।';

  @override
  String get locationPermissionDeniedAction => 'अनुमति फिर से माँगें';

  @override
  String get locationPermissionBlockedTitle => 'अनुमति अवरुद्ध';

  @override
  String get locationPermissionBlockedBody =>
      'स्थान अनुमति स्थायी रूप से अवरुद्ध है। कृपया इसे सिस्टम ऐप सेटिंग्स में सक्षम करें।';

  @override
  String get locationPermissionBlockedAction => 'ऐप सेटिंग्स खोलें';

  @override
  String get locationServiceDisabledTitle => 'GPS सेवा बंद है';

  @override
  String get locationServiceDisabledBody =>
      'सिस्टम स्थान सेवाएँ फ़िलहाल बंद हैं। कृपया उन्हें अपनी सेटिंग्स में चालू करें।';

  @override
  String get locationServiceDisabledAction => 'स्थान सेवाएँ सक्षम करें';

  @override
  String get locationSessionExpiredTitle => 'सुरक्षित सत्र समाप्त';

  @override
  String get locationSessionExpiredBody =>
      'आपका अल्पकालिक DPoP-बाउंड एक्सेस टोकन (2 मिनट की अवधि) EMM सर्वर पर समाप्त हो गया है। नए क्रिप्टोग्राफ़िक हैंडऑफ़ के लिए पुनः प्रमाणीकरण करें।';

  @override
  String get locationSessionExpiredAction => 'प्रमाणित करें और फिर लॉगिन करें';

  @override
  String locationFetchFailed(String error) {
    return 'स्थान प्राप्त नहीं हो सका: $error';
  }

  @override
  String get locationUnknownError => 'अज्ञात त्रुटि';

  @override
  String get locationSectionCoordinates => 'GPS निर्देशांक';

  @override
  String get locationLatitude => 'अक्षांश';

  @override
  String get locationLongitude => 'देशांतर';

  @override
  String get locationAccuracy => 'सटीकता';

  @override
  String get locationSectionAltitudeSpeed => 'ऊँचाई और गति';

  @override
  String get locationAltitude => 'ऊँचाई';

  @override
  String get locationSpeed => 'गति';

  @override
  String get locationViewInMaps => 'मैप्स में देखें';

  @override
  String get locationViewInMapsSubtitle =>
      'इन निर्देशांकों को अपने मैप ऐप में खोलें';

  @override
  String get locationSectionGeocoded => 'जियोकोडेड पता';

  @override
  String get locationResolvedAddress => 'प्राप्त पता';

  @override
  String get locationMapsUnavailable => 'कोई मैप ऐप नहीं खोला जा सका।';

  @override
  String locationMapsError(String error) {
    return 'मैप्स नहीं खोले जा सके: $error';
  }

  @override
  String get locationSpoofBlockedTitle => 'स्थान रीडिंग अस्वीकृत';

  @override
  String get locationSpoofBlockedBody =>
      'यह रीडिंग आपके डिवाइस के GPS से नहीं आई है। इसे रद्द कर दिया गया है और आपके प्रशासक को सूचित कर दिया गया है। स्थान बदलने वाला कोई भी ऐप हटाएँ, डेवलपर विकल्पों में मॉक लोकेशन बंद करें, फिर दोबारा जाँचें।';

  @override
  String get locationSpoofBlockedAction => 'स्थान सेटिंग्स खोलें';

  @override
  String get locationSpoofBlockedRetry => 'दोबारा जाँचें';

  @override
  String get locationSpoofWarningTitle => 'स्थान स्पूफ किया जा सकता है';

  @override
  String get locationSpoofWarningDetail =>
      'इस डिवाइस का स्थान नकली बना सकने वाला सॉफ़्टवेयर मिला है। नीचे दी गई रीडिंग समीक्षा के लिए चिह्नित करके भेजी जा रही है।';

  @override
  String get locationSpoofSignalsHeader => 'यह किस कारण से हुआ';

  @override
  String get locationSpoofSignalMockFlag =>
      'Android ने इस रीडिंग को मॉक लोकेशन बताया है';

  @override
  String get locationSpoofSignalMockApp =>
      'कोई ऐप डिवाइस के मॉक लोकेशन प्रदाता के रूप में चुना गया है';

  @override
  String get locationSpoofSignalLegacySetting =>
      '\"मॉक लोकेशन की अनुमति\" चालू है';

  @override
  String locationSpoofSignalKnownApp(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ज्ञात स्थान-नकली ऐप इंस्टॉल हैं',
      one: 'एक ज्ञात स्थान-नकली ऐप इंस्टॉल है',
    );
    return '$_temp0';
  }

  @override
  String get locationSpoofSignalMockPermission =>
      'किसी इंस्टॉल किए गए ऐप के पास मॉक लोकेशन अनुमति है';

  @override
  String get locationSpoofSignalAnomaly =>
      'सेंसर मान वास्तविक GPS रीडिंग जैसे नहीं लगते';

  @override
  String locationSpoofSignalJump(String speed) {
    return 'दो रीडिंग के बीच डिवाइस $speed किमी/घंटा की गति से चला प्रतीत हुआ';
  }

  @override
  String get locationSpoofSignalDeveloperOptions => 'डेवलपर विकल्प चालू हैं';

  @override
  String unitMeters(String value) {
    return '$value मीटर';
  }

  @override
  String unitMetersPerSecond(String value) {
    return '$value मी/से';
  }

  @override
  String get enrollTitle => 'अपना डिवाइस नामांकित करें';

  @override
  String get enrollSubtitle =>
      'चुनें कि आप अपने संगठन से कैसे जुड़ना चाहते हैं।';

  @override
  String get enrollQrTitle => 'QR कोड स्कैन करें';

  @override
  String get enrollQrBody => 'कैमरे को IT द्वारा दिए गए QR कोड पर लक्षित करें।';

  @override
  String get enrollQrBadge => 'अनुशंसित';

  @override
  String get enrollUrlOptionTitle => 'कोड मैन्युअल रूप से दर्ज करें';

  @override
  String get enrollUrlOptionBody =>
      'IT द्वारा भेजा गया नामांकन लिंक या टोकन टाइप करें।';

  @override
  String get enrollSkipDebug => 'नामांकन छोड़ें (डिबग)';

  @override
  String get enrollSkipDebugSemantic => 'नामांकन छोड़ें, केवल डिबग';

  @override
  String get enrollUrlHeading => 'नामांकन विवरण दर्ज करें';

  @override
  String get enrollUrlBody =>
      'आपकी IT टीम द्वारा भेजा गया नामांकन लिंक या टोकन यहाँ पेस्ट करें। हम इसे Android को सौंपेंगे ताकि आपकी सुरक्षित कार्य प्रोफ़ाइल बन सके।';

  @override
  String get enrollUrlLabel => 'नामांकन लिंक या टोकन';

  @override
  String get enrollUrlHint =>
      'https://enterprise.google.com/android/enroll?et=…';

  @override
  String get enrollUrlStart => 'नामांकन शुरू करें';

  @override
  String get enrollUrlErrorEmpty =>
      'IT द्वारा दिया गया नामांकन लिंक या टोकन दर्ज करें।';

  @override
  String get enrollUrlErrorInvalid =>
      'यह नामांकन लिंक या टोकन नहीं लगता। IT द्वारा भेजे गए विवरण की जाँच करें।';

  @override
  String get qrScanHint =>
      'अपने कैमरे को IT द्वारा दिए गए QR कोड पर लक्षित करें।';

  @override
  String get qrScanNotEnrollment =>
      'यह कोड डिवाइस नामांकन नहीं है। कैमरे को IT द्वारा भेजे गए QR कोड पर लक्षित करें।';

  @override
  String get qrPermissionDenied =>
      'QR कोड स्कैन करने के लिए कैमरा अनुमति आवश्यक है। इसे सेटिंग्स में सक्षम करके फिर से कोशिश करें।';

  @override
  String get qrCameraUnavailable => 'कैमरा शुरू नहीं किया जा सका।';

  @override
  String get handoffHeading => 'Android में नामांकन पूरा करें';

  @override
  String get handoffBody =>
      'हमने आपका नामांकन कोड Android को सौंप दिया है, जो आपकी सुरक्षित कार्य प्रोफ़ाइल बनाएगा और Android Device Policy सेट अप करेगा।';

  @override
  String get handoffStep1 =>
      'कार्य प्रोफ़ाइल बनाने के लिए स्क्रीन पर दिख रहे Android सेटअप का पालन करें।';

  @override
  String get handoffStep2 =>
      'प्रबंधित ऐप कार्य प्रोफ़ाइल के भीतर स्वतः पुनः इंस्टॉल हो जाता है।';

  @override
  String get handoffStep3 =>
      'अपनी कार्य प्रोफ़ाइल से ऐप खोलें। यह स्वतः नामांकित होकर आपको साइन इन कर देगा।';

  @override
  String get handoffOpenSetup => 'Android सेटअप खोलें';

  @override
  String get handoffOpening => 'खोला जा रहा है…';

  @override
  String get handoffScannedTitle => 'नामांकन विवरण';

  @override
  String get handoffTokenLabel => 'नामांकन टोकन';

  @override
  String get handoffWifiLabel => 'वाई-फ़ाई नेटवर्क';

  @override
  String get handoffChooseAnother => 'दूसरा तरीका चुनें';

  @override
  String get handoffErrorTitle => 'नामांकन शुरू नहीं हो सका';

  @override
  String get handoffInvalidQr =>
      'यह कार्य प्रोफ़ाइल नामांकन नहीं है। IT से नामांकन QR कोड, लिंक या टोकन माँगें।';

  @override
  String get handoffCouldNotOpen =>
      'Android नामांकन प्रक्रिया नहीं खोली जा सकी। सुनिश्चित करें कि Android Device Policy उपलब्ध है, फिर पुनः प्रयास करें।';

  @override
  String handoffFailed(String error) {
    return 'नामांकन शुरू करने में विफल: $error';
  }

  @override
  String get profileTitle => 'प्रबंधन प्रोफ़ाइल';

  @override
  String get profileErrorTitle => 'प्रोफ़ाइल लोड नहीं हो सकी';

  @override
  String get profileFallbackName => 'प्रोफ़ाइल';

  @override
  String get profileManagedByOrg => 'आपके संगठन द्वारा प्रबंधित';

  @override
  String profileManagedByOrgWithMode(String mode) {
    return '$mode · आपके संगठन द्वारा प्रबंधित';
  }

  @override
  String profileDeviceCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count डिवाइस',
      one: '1 डिवाइस',
    );
    return '$_temp0';
  }

  @override
  String profileUpdatedOn(String date) {
    return '$date को अपडेट किया गया';
  }

  @override
  String get sectionSupport => 'सहायता';

  @override
  String get sectionGeneralSettings => 'सामान्य सेटिंग्स';

  @override
  String get sectionAppearance => 'दिखावट';

  @override
  String get sectionPasscode => 'पासकोड';

  @override
  String sectionManagedApps(int count) {
    return 'प्रबंधित ऐप्स · $count';
  }

  @override
  String get sectionRestrictions => 'प्रतिबंध';

  @override
  String get specAppPermissions => 'ऐप अनुमतियाँ';

  @override
  String get specAppPermissionsHint =>
      'यह नियंत्रित करता है कि कैमरा या लोकेशन जैसी चीज़ों का उपयोग करने से पहले ऐप्स को अनुमति माँगनी होगी या नहीं।';

  @override
  String get specScreenCapture => 'स्क्रीन कैप्चर';

  @override
  String get specSystemUpdates => 'सिस्टम अपडेट';

  @override
  String get specUpdateWindow => 'अपडेट अवधि';

  @override
  String get specFreezePeriods => 'फ़्रीज़ अवधि';

  @override
  String get specIconSize => 'आइकन आकार';

  @override
  String get specOrientation => 'ओरिएंटेशन';

  @override
  String get specSignature => 'हस्ताक्षर';

  @override
  String get specComplexity => 'जटिलता';

  @override
  String get specStrongAuthTimeout => 'स्ट्रॉन्ग-ऑथ टाइमआउट';

  @override
  String get valueBlocked => 'अवरुद्ध';

  @override
  String get valueAllowed => 'अनुमत';

  @override
  String get installTypeRequired => 'आवश्यक';

  @override
  String get installTypeInstalled => 'इंस्टॉल';

  @override
  String get installTypeAvailable => 'उपलब्ध';

  @override
  String get installTypeBlocked => 'अवरुद्ध';

  @override
  String get launcherOrganization => 'संगठन';

  @override
  String get launcherAdminExit => 'एडमिन एग्ज़िट';

  @override
  String get launcherWebKioskPlaceholder =>
      'वेब कियोस्क प्लेसहोल्डर। नेटिव बिल्ड यहाँ WebView एम्बेड करेगा।';

  @override
  String get launcherSingleAppMode => 'सिंगल-ऐप मोड';

  @override
  String get launcherDeviceLocked => 'डिवाइस लॉक है';

  @override
  String launcherDeviceLockedWithOrg(String organization) {
    return '$organization · डिवाइस लॉक है';
  }

  @override
  String get launcherUnlocksWhenPolicyAllows =>
      'नीति अनुमति देने पर अनलॉक होगा';

  @override
  String launcherUnlocksAt(String time) {
    return '$time बजे अनलॉक होगा';
  }

  @override
  String get launcherNeedHelp => 'मदद चाहिए?';

  @override
  String launcherSingleAppPinnedTo(String app) {
    return 'यह डिवाइस $app पर पिन किया गया है। अन्य ऐप्स तक पहुँच चाहिए तो IT से संपर्क करें।';
  }

  @override
  String get launcherSingleAppFallback => 'आपका पिन किया गया ऐप';

  @override
  String launcherEnterPasscode(int length) {
    return '$length-अंकों का एडमिन पासकोड दर्ज करें';
  }

  @override
  String get launcherNoAppsTitle => 'अभी कोई ऐप नहीं';

  @override
  String get launcherNoAppsBody =>
      'आपके व्यवस्थापक ने कोई ऐप असाइन नहीं किया है।';

  @override
  String get launcherIncorrectPasscode => 'गलत पासकोड';

  @override
  String get launcherTooManyAttempts =>
      'बहुत अधिक प्रयास। थोड़ी देर बाद कोशिश करें';

  @override
  String get launcherBatteryUnknown => 'बैटरी स्तर अज्ञात';

  @override
  String launcherBatteryPercent(int percent) {
    return 'बैटरी $percent प्रतिशत';
  }

  @override
  String get launcherWifiUnknown => 'Wi-Fi स्थिति अज्ञात';

  @override
  String get launcherWifiConnected => 'Wi-Fi कनेक्टेड';

  @override
  String get launcherWifiDisconnected => 'Wi-Fi डिस्कनेक्टेड';

  @override
  String get bgLocationRequiredTitle => 'स्थान की अनुमति आवश्यक है';

  @override
  String get bgLocationRequiredBody =>
      'यह डिवाइस अपना स्थान C-DoT डिवाइस प्रबंधन को भेजता है। ऐप बंद होने पर भी रिपोर्टिंग जारी रहे, इसके लिए \"हमेशा अनुमति दें\" चुनें।';

  @override
  String get bgLocationGrantAction => 'स्थान की अनुमति दें';

  @override
  String get bgLocationPermanentlyDeniedBody =>
      'इस ऐप के लिए स्थान की अनुमति बंद है। सेटिंग्स खोलें और स्थान को \"हमेशा अनुमति दें\" पर सेट करें।';

  @override
  String get bgLocationOpenAppSettings => 'ऐप सेटिंग्स खोलें';

  @override
  String get bgLocationServicesOffTitle => 'स्थान बंद है';

  @override
  String get bgLocationServicesOffBody =>
      'डिवाइस अपना स्थान भेज सके, इसके लिए अपनी डिवाइस सेटिंग्स में स्थान चालू करें।';

  @override
  String get bgLocationOpenLocationSettings => 'स्थान सेटिंग्स खोलें';

  @override
  String get bgLocationWhyFooter =>
      'आपका स्थान आपके संगठन के डिवाइस प्रबंधन सर्वर को भेजा जाता है। इसे किसी और के साथ साझा नहीं किया जाता।';
}
