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
  String get tabHome => 'Home';

  @override
  String get tabApps => 'Apps';

  @override
  String get tabMessages => 'Messages';

  @override
  String get tabSupport => 'Support';

  @override
  String get tabSettings => 'Settings';

  @override
  String get welcomeHeading => 'Welcome to CDOT UMDM';

  @override
  String get welcomeBody =>
      'Your device\'s companion for staying connected, compliant, and productive at work.';

  @override
  String get welcomeGetStarted => 'Get started';

  @override
  String get welcomeSignIn => 'Already enrolled? Sign in';

  @override
  String get genericRetry => 'Retry';

  @override
  String get genericCancel => 'Cancel';

  @override
  String get genericContinue => 'Continue';

  @override
  String get complianceCompliant => 'Compliant';

  @override
  String get complianceActionRequired => 'Action required';

  @override
  String get complianceNotCompliant => 'Not compliant';
}
