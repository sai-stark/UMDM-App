import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../device/services/mdm_config_service.dart';

/// Result of the startup enrollment check.
enum EnrollmentCheckResult {
  /// Managed config has valid credentials — skip login, go straight to home.
  silentEnrollment,

  /// No managed config identity found — show the manual login screen.
  manualLoginRequired,
}

/// Runs once at app startup to determine whether the user should be silently
/// enrolled (device provisioned by IT, running inside a managed work profile)
/// or shown the manual enrollment screen.
///
/// Decision signal: **managed configuration presence**. The OS only hands
/// managed app configuration to the copy of the app running inside a managed
/// (work) profile — a Play-Store or USB-debug install in the personal profile
/// receives nothing and falls back to [AppConfig.defaults]. This is read
/// natively (Android `RestrictionsManager`) and is per-app-instance, so unlike
/// device-wide admin enumeration it correctly distinguishes the work-profile
/// copy from a sideloaded personal-profile copy on the same device.
///
///   • managed config present  → silent enrollment (skip straight to the app)
///   • no managed config        → manual enrollment required (QR / URL picker)
class SilentEnrollmentService {
  final MdmConfigService _mdmConfigService;

  SilentEnrollmentService({MdmConfigService? mdmConfigService})
      : _mdmConfigService = mdmConfigService ?? MdmConfigService();

  /// Performs the startup check and returns the appropriate [EnrollmentCheckResult].
  Future<EnrollmentCheckResult> check() async {
    try {
      // Signal A — native: is this app instance running inside a DPC-managed
      // (work) profile or fully-managed device? On a BYOD device the personal
      // profile (user 0) has no profile owner, so this is false there.
      final provisioning = await _mdmConfigService.getProvisioningState();
      final inWorkProfile = provisioning.isManaged;

      // Signal B — managed app configuration the OS handed THIS app instance.
      // Present only inside the managed/work profile; empty for a personal
      // (Play Store / USB-debug) install.
      final config = await _mdmConfigService.load();
      final managedConfigPresent = !config.isUsingDefaults;

      // Either signal is sufficient — they cover different provisioning setups
      // (native owner works even with no app config pushed; managed config
      // works even if getActiveAdmins() hides the DPC from a non-admin app).
      final managed = inWorkProfile || managedConfigPresent;

      debugPrint(
        '[SilentEnrollment] DECISION → ${managed ? "SILENT (managed/work profile)" : "MANUAL (personal profile)"} | '
        'inWorkProfile=$inWorkProfile '
        '(profileOwner=${provisioning.profileOwner}, deviceOwner=${provisioning.deviceOwner}) | '
        'managedConfigPresent=$managedConfigPresent '
        '(source=${config.enrollmentSource}, userEmail=${config.userEmail != null})',
      );

      return managed
          ? EnrollmentCheckResult.silentEnrollment
          : EnrollmentCheckResult.manualLoginRequired;
    } catch (e) {
      debugPrint('[SilentEnrollment] check failed ($e) — falling back to manual enrollment.');
      return EnrollmentCheckResult.manualLoginRequired;
    }
  }
}

// ── Riverpod wiring ──────────────────────────────────────────────────────────

final silentEnrollmentServiceProvider = Provider<SilentEnrollmentService>(
  (_) => SilentEnrollmentService(),
);

/// Runs the enrollment check once at startup.
/// The router watches this to decide whether to show the login screen.
final silentEnrollmentCheckProvider =
    FutureProvider<EnrollmentCheckResult>((ref) async {
  final service = ref.read(silentEnrollmentServiceProvider);
  return service.check();
});

/// Convenience: true when the managed-config identity was successfully detected.
final isEnrolledViaManagedConfigProvider = Provider<bool>((ref) {
  return ref
          .watch(silentEnrollmentCheckProvider)
          .valueOrNull ==
      EnrollmentCheckResult.silentEnrollment;
});
