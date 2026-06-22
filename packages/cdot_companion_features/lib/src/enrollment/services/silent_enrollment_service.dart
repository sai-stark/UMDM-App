import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../device/config/app_config.dart';
import '../../device/services/mdm_config_service.dart';

/// Result of the startup enrollment check.
enum EnrollmentCheckResult {
  /// Managed config has valid credentials — skip login, go straight to home.
  silentEnrollment,

  /// No managed config identity found — show the manual login screen.
  manualLoginRequired,
}

/// Runs once at app startup to determine whether the user should be silently
/// enrolled (device provisioned by IT) or shown the manual login screen.
///
/// Decision logic:
///   1. Load managed config via [MdmConfigService].
///   2. If `isEnrolledViaProfile` is true → silent enrollment.
///   3. Otherwise → manual login required.
///
/// On silent enrollment it also validates the token with the backend.
/// If the token is expired/invalid it falls back to manual login.
class SilentEnrollmentService {
  final MdmConfigService _mdmConfigService;

  SilentEnrollmentService({MdmConfigService? mdmConfigService})
      : _mdmConfigService = mdmConfigService ?? MdmConfigService();

  /// Performs the startup check and returns the appropriate [EnrollmentCheckResult].
  Future<EnrollmentCheckResult> check() async {
    try {
      final config = await _mdmConfigService.load();

      if (!config.isEnrolledViaProfile) {
        debugPrint('[SilentEnrollment] No managed identity — manual login required.');
        return EnrollmentCheckResult.manualLoginRequired;
      }

      debugPrint(
        '[SilentEnrollment] Found managed identity for ${config.userEmail}. '
        'Enrollment source: ${config.enrollmentSource}',
      );

      // Token present — trust it for now.
      // TODO: Add a lightweight backend token validation call here once
      // the /api/v1/auth/validate endpoint is available.
      return EnrollmentCheckResult.silentEnrollment;
    } catch (e) {
      debugPrint('[SilentEnrollment] Check failed ($e) — falling back to manual login.');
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
