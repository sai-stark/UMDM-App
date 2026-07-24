// ignore: unused_import
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/app_config_entry.dart';

/// Fetches managed configuration data from the UEM backend.
///
/// Two endpoints are consumed:
///   1. `GET /api/v1/managed-config/apps`
///      Returns app package names and their raw config templates.
///   2. `GET /api/v1/managed-config/user-attributes`
///      Returns per-user attribute values (email, domain, etc.) for wildcard substitution.
///
/// When the backend endpoints are not yet available (404 / connection error),
/// this repository falls back gracefully and returns empty data so the rest
/// of the feature still compiles and can be wired up incrementally.
class ManagedConfigRepository {
  final String baseUrl;
  // ignore: unused_field
  final http.Client _client;

  ManagedConfigRepository({
    required this.baseUrl,
    http.Client? client,
  }) : _client = client ?? http.Client();

  // ── App config templates ───────────────────────────────────────────────────

  /// Returns the list of apps managed by the DPC along with their raw config
  /// templates (may contain wildcard tokens like `$USER_EMAIL`).
  ///
  /// Expected response shape:
  /// ```json
  /// {
  ///   "apps": [
  ///     {
  ///       "packageName": "com.google.android.gm",
  ///       "displayName": "Gmail",
  ///       "config": { "email": "$USER_EMAIL", "domain": "$DOMAIN" }
  ///     }
  ///   ]
  /// }
  /// ```
  Future<List<AppConfigEntry>> fetchManagedApps() async {
    // DISABLED for now: only the 4 core API calls (handoff, telemetry,
    // detailed-device-summary, profiles) may hit the network. This
    // managed-config endpoint is not among them, so the network call is
    // commented out and an empty list is returned instead. Re-enable the block
    // below to restore `GET /api/v1/managed-config/apps`.
    debugPrint(
      '[ManagedConfigRepo] fetchManagedApps skipped — network call disabled.',
    );
    return [];

    // ignore: dead_code
    // final uri = Uri.parse('$baseUrl/api/v1/managed-config/apps');
    // try {
    //   final response = await _client.get(
    //     uri,
    //     headers: {'Content-Type': 'application/json'},
    //   );
    //
    //   if (response.statusCode == 200) {
    //     final body = jsonDecode(response.body) as Map<String, dynamic>;
    //     final apps = body['apps'] as List<dynamic>? ?? [];
    //     return apps.map((e) {
    //       final map = e as Map<String, dynamic>;
    //       return AppConfigEntry(
    //         packageName: map['packageName'] as String,
    //         displayName: map['displayName'] as String?,
    //         rawConfig:
    //             (map['config'] as Map<String, dynamic>?) ?? {},
    //       );
    //     }).toList();
    //   } else {
    //     debugPrint(
    //         '[ManagedConfigRepo] fetchManagedApps: HTTP ${response.statusCode}');
    //     return [];
    //   }
    // } catch (e) {
    //   debugPrint('[ManagedConfigRepo] fetchManagedApps error: $e');
    //   return [];
    // }
  }

  // ── User attributes ────────────────────────────────────────────────────────

  /// Returns user-specific attribute values for wildcard substitution.
  ///
  /// Expected response shape:
  /// ```json
  /// {
  ///   "USER_EMAIL": "john.doe@company.com",
  ///   "USERID": "john.doe",
  ///   "DOMAIN": "company.com",
  ///   "DEVICE_SERIAL": "ABC123XYZ",
  ///   "DISPLAY_NAME": "John Doe"
  /// }
  /// ```
  Future<UserAttributes> fetchUserAttributes() async {
    // DISABLED for now: only the 4 core API calls (handoff, telemetry,
    // detailed-device-summary, profiles) may hit the network. This
    // managed-config endpoint is not among them, so the network call is
    // commented out and empty attributes are returned instead. Re-enable the
    // block below to restore `GET /api/v1/managed-config/user-attributes`.
    debugPrint(
      '[ManagedConfigRepo] fetchUserAttributes skipped — network call disabled.',
    );
    return const UserAttributes();

    // ignore: dead_code
    // final uri = Uri.parse('$baseUrl/api/v1/managed-config/user-attributes');
    // try {
    //   final response = await _client.get(
    //     uri,
    //     headers: {'Content-Type': 'application/json'},
    //   );
    //
    //   if (response.statusCode == 200) {
    //     final body = jsonDecode(response.body) as Map<String, dynamic>;
    //     return UserAttributes.fromJson(body);
    //   } else {
    //     debugPrint(
    //         '[ManagedConfigRepo] fetchUserAttributes: HTTP ${response.statusCode}');
    //     return const UserAttributes();
    //   }
    // } catch (e) {
    //   debugPrint('[ManagedConfigRepo] fetchUserAttributes error: $e');
    //   return const UserAttributes();
    // }
  }
}
