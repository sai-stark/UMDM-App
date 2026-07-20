import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../device/services/uemb_api_client.dart';
import '../../device/state/device_providers.dart';
import '../models/android_profile.dart';

/// Fetches the management profile applied to this device from the UEM console
/// (`GET /uemb/android/profiles/{id}`).
///
/// The profile UUID and API base URL come from managed config (see [AppConfig]);
/// they fall back to sample defaults until the DPC provisions the real values.
/// Failures surface to the screen's error view, which offers a retry.
final deviceProfileProvider = FutureProvider<AndroidProfile>((ref) async {
  final config = await ref.watch(mdmConfigProvider.future);
  final client = UembApiClient(config);
  final json = await client.getProfile(config.profileId);
  return AndroidProfile.fromJson(json);
});
