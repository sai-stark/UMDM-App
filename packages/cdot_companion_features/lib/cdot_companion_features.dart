/// Public surface of the main-app features (everything that isn't the
/// launcher). The app assembles these into a navigator via its router.
library cdot_companion_features;

// Shared presentation
export 'src/common/error_presentation.dart';
export 'src/common/widgets/async_body.dart';
export 'src/common/widgets/dossier.dart';
export 'src/common/widgets/sync_pending_view.dart';

// Enrollment
export 'src/enrollment/screens/qr_scan_screen.dart';
export 'src/enrollment/screens/enroll_url_screen.dart';
export 'src/enrollment/screens/enroll_handoff_screen.dart';
export 'src/enrollment/screens/enroll_method_screen.dart';
export 'src/enrollment/models/enrollment_payload.dart';
export 'src/enrollment/services/silent_enrollment_service.dart';
export 'src/enrollment/services/work_profile_provisioning_service.dart';
export 'src/enrollment/state/enrollment_providers.dart';

// Account
export 'src/account/models/account_user.dart';
export 'src/account/screens/account_detail_screen.dart';
export 'src/account/state/account_providers.dart';

// Home
export 'src/home/screens/home_screen.dart';
export 'src/home/state/home_providers.dart';

// App catalog
export 'src/app_catalog/screens/app_catalog_screen.dart';
export 'src/app_catalog/screens/app_detail_screen.dart';
export 'src/app_catalog/models/installed_app.dart';
export 'src/app_catalog/services/installed_apps_service.dart';
export 'src/app_catalog/state/catalog_providers.dart';
export 'src/app_catalog/state/installed_apps_providers.dart';
export 'src/app_catalog/widgets/app_icon.dart';

// Device
export 'src/device/screens/background_location_gate.dart';
export 'src/device/screens/compliance_screen.dart';
export 'src/device/screens/device_info_screen.dart';
export 'src/device/screens/device_summary_screen.dart';
export 'src/device/screens/location_details_screen.dart';
export 'src/device/screens/debug_config_screen.dart';
export 'src/device/screens/network_log_screen.dart';
export 'src/device/models/device_summary.dart';
export 'src/device/state/device_providers.dart';
export 'src/device/state/device_summary_providers.dart';
export 'src/device/config/app_config.dart';
export 'src/device/services/background_tracking_service.dart';
export 'src/device/services/tracking_sync_controller.dart';
export 'src/device/services/clock_sync_service.dart';
export 'src/device/services/connectivity_service.dart';
export 'src/device/services/data_cache_service.dart';
export 'src/device/services/location_spoof_detector.dart';
export 'src/device/services/payload_service.dart';
export 'src/device/services/uemb_api_client.dart';

// Profile
export 'src/profile/screens/profile_detail_screen.dart';
export 'src/profile/models/android_profile.dart';
export 'src/profile/state/profile_providers.dart';

// Messages
export 'src/messages/screens/message_detail_screen.dart';
export 'src/messages/screens/messages_list_screen.dart';
export 'src/messages/state/messages_providers.dart';

// Support
export 'src/support/screens/support_screen.dart';

// Settings
export 'src/settings/screens/about_screen.dart';
export 'src/settings/screens/settings_screen.dart';
export 'src/settings/state/settings_providers.dart';

// Security (debug-only)
export 'src/security/screens/security_debug_screen.dart';

// Managed Scope Delegation
export 'src/managed_config/managed_config.dart';
