/// Managed Scope Delegation feature.
///
/// Allows the companion app (as a DPC delegate) to read, resolve wildcards in,
/// and re-apply managed app configurations for other apps on the device.
///
/// Usage — wire [managedConfigProvider] in your app at startup:
/// ```dart
/// ref.watch(managedConfigProvider);
/// ```
/// The notifier subscribes to [Intent.ACTION_APPLICATION_RESTRICTIONS_CHANGED]
/// automatically and runs the pipeline on every DPC push.
library managed_config;

export 'models/app_config_entry.dart';
export 'services/managed_config_delegate_service.dart';
export 'services/managed_config_repository.dart';
export 'services/managed_config_resolver.dart';
export 'state/managed_config_providers.dart';
