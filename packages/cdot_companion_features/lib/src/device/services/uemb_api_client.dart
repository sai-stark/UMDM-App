import 'dart:convert';

import 'package:cdot_security/cdot_security.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../config/constants.dart';
import 'clock_sync_service.dart';
import 'connectivity_service.dart';
import 'dpop_proof_log.dart';
import 'network_log_interceptor.dart';
import 'payload_service.dart';

/// Thin, read-only client for the UEM console REST API — the backend that
/// serves the management profile and the detailed device summary.
///
/// It deliberately returns decoded JSON (`Map`/`List`) rather than typed
/// models so each feature owns its own parsing. Every call is mirrored into
/// [NetworkLogService] so it shows up in the debug Network Logs screen next to
/// the telemetry traffic.
///
/// Like every call except the handoff, requests are DPoP-bound: a
/// [DpopInterceptor] attaches `Authorization: DPoP <token>` plus a freshly
/// signed `DPoP` proof, and replays once when the server demands a nonce.
class UembApiClient {
  UembApiClient(this.config, {Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: config.baseUrl,
                connectTimeout: config.httpTimeout,
                receiveTimeout: config.httpTimeout,
                responseType: ResponseType.json,
              ),
            ) {
    if (_dio.interceptors.whereType<DpopInterceptor>().isEmpty) {
      _dio.interceptors.add(
        DpopInterceptor(
          dio: _dio,
          proofBuilder: DpopProofBuilder(
            keystore: KeystoreService(),
            keyAlias: AppConstants.dpopKeyAlias,
            htm: config.dpopHtm,
            htu: config.dpopHtu,
            incrementIat: config.incrementIat,
            decrementIat: config.decrementIat,
            onProofSigned: dpopProofLogger(
              config,
              tag: '[UembApi]',
              request: 'a UEM console call',
            ),
          ),
          nonceCache: DpopNonceCache(),
          // Prefer the DPoP-bound access token minted by the handoff; fall
          // back to the enrollment token the DPC pushed via managed config.
          accessTokenProvider: () async =>
              PayloadService.accessToken ?? config.authToken,
          onProofRejected: ClockSyncService.retryHook(config),
        ),
      );
    }
    // Added last so it captures the Authorization/DPoP headers the interceptor
    // above injects, and mirrors every call into the Network Logs screen.
    if (_dio.interceptors.whereType<NetworkLogInterceptor>().isEmpty) {
      _dio.interceptors.add(NetworkLogInterceptor());
    }
  }

  final AppConfig config;
  final Dio _dio;

  /// `GET /{platform}/devices/{deviceId}/effective-profile` → the full
  /// [AndroidProfile] JSON currently in force on the device.
  Future<Map<String, dynamic>> getEffectiveProfile(String deviceId) async {
    final data = await _getJson(
      config
          .path(AppConstants.effectiveProfilePath)
          .replaceAll('{deviceId}', deviceId),
    );
    return _asMap(data);
  }

  /// `GET /{platform}/devices/{deviceId}/applications?pageNumber&pageSize` →
  /// one page of the device's installed applications (`{page, content: [...]}`).
  Future<Map<String, dynamic>> getDeviceApplications(
    String deviceId, {
    int pageNumber = 0,
    int pageSize = 20,
  }) async {
    final data = await _getJson(
      config
          .path(AppConstants.applicationsPath)
          .replaceAll('{deviceId}', deviceId),
      query: {
        'pageNumber': pageNumber,
        'pageSize': pageSize,
      },
    );
    return _asMap(data);
  }

  /// `GET /{platform}/detailed-device-summary?pageNumber&pageSize&ids` → the
  /// paged summary envelope (`{page, content: [...]}`).
  Future<Map<String, dynamic>> getDetailedDeviceSummary(
    String deviceId, {
    int pageNumber = 0,
    int pageSize = 1,
  }) async {
    final data = await _getJson(
      config.path(AppConstants.deviceSummaryPath),
      query: {
        'pageNumber': pageNumber,
        'pageSize': pageSize,
        'ids': deviceId,
      },
    );
    return _asMap(data);
  }

  /// `GET /api/admin/users/{userId}` → the Keycloak `UserRepresentation` for
  /// the employee this device is assigned to.
  ///
  /// Unlike every other call here the path carries no `{platform}` segment:
  /// this is the Keycloak admin service, the same one that answers the clock
  /// probe, not the device console.
  Future<Map<String, dynamic>> getUser(String userId) async {
    final data = await _getJson(
      config.userApiPath.replaceAll('{userId}', Uri.encodeComponent(userId)),
    );
    return _asMap(data);
  }

  /// `DELETE /{platform}/devices/{deviceId}` → unenrolls this device. The
  /// console drops the record and stops managing the device.
  ///
  /// The one write this client makes, and it is destructive: once the record is
  /// gone this install has no identity left to authenticate with, so there is
  /// no in-app path back. Callers must confirm with the user first.
  Future<void> deleteDevice(String deviceId) async {
    await _delete(
      config.path(AppConstants.devicePath).replaceAll('{deviceId}', deviceId),
    );
  }

  // ── internals ──────────────────────────────────────────────────────────────

  Future<void> _delete(String path, {bool retried = false}) async {
    // Same two pre-flight guards the reads use — see [_getJson]. Worth even
    // more here: a DELETE that dies on a connect timeout leaves the user unsure
    // whether the device was unenrolled or not.
    await ConnectivityService.instance.ensureOnline('DELETE $path');

    final token = PayloadService.accessToken ?? config.authToken;
    if (token == null || token.isEmpty) {
      debugPrint(
        '[UembApi] ✖ $path not sent — no session token (handoff incomplete).',
      );
      throw DeviceIdentityException.noSession;
    }

    try {
      debugPrint('[UembApi] → DELETE ${_resolve(path, null)}');
      final response = await _dio.delete<dynamic>(
        path,
        options: Options(headers: const {'Accept': 'application/json'}),
      );
      final code = response.statusCode ?? 0;
      if (code < 200 || code >= 300) {
        throw UembApiException('HTTP $code', statusCode: code);
      }
      debugPrint('[UembApi] ✔ DELETE $path → $code');
    } on DioException catch (e) {
      if (await _recoverSession(e, retried: retried)) {
        return _delete(path, retried: true);
      }
      throw await translateDioError(e);
    }
  }

  /// True when [e] is the server saying the access token is no longer good
  /// *and* a new session was obtained, so the call is worth making again.
  ///
  /// Deliberately narrow. A 401 carrying a DPoP proof challenge belongs to the
  /// interceptor, which re-signs and retries on its own; re-minting the session
  /// for one would spend a handoff on something a new token cannot fix. And a
  /// call that has already been retried once is not retried again — a second
  /// 401 on a fresh token is telling us something else.
  Future<bool> _recoverSession(DioException e, {required bool retried}) async {
    final response = e.response;
    if (retried || response == null || response.statusCode != 401) return false;
    if (PayloadService.isProofChallenge(response)) return false;

    debugPrint('[UembApi] ↻ 401 — re-establishing the session and retrying once.');
    return PayloadService(config).ensureSession(force: true);
  }

  Future<Object?> _getJson(
    String path, {
    Map<String, dynamic>? query,
    bool retried = false,
  }) async {
    // Asked before the token check: with no network path there was never going
    // to be a handshake either, so "you're offline" is the honest reason for
    // both. Fails fast rather than spending the full connect timeout on a
    // request that cannot leave the device.
    await ConnectivityService.instance.ensureOnline('GET $path');

    // Every endpoint but the handoff is authenticated. Without a token the
    // request can only come back 401, so don't spend a round trip on it —
    // fail here with something the screen can show instead.
    final token = PayloadService.accessToken ?? config.authToken;
    if (token == null || token.isEmpty) {
      debugPrint(
        '[UembApi] ✖ $path not sent — no session token (handoff incomplete).',
      );
      throw DeviceIdentityException.noSession;
    }

    final headers = <String, String>{
      'Accept': 'application/json',
    };

    // The request/response is mirrored into the Network Logs screen by the
    // [NetworkLogInterceptor] on `_dio`, so no manual logging is needed here.
    final url = _resolve(path, query);

    try {
      debugPrint('[UembApi] → GET $url');
      final response = await _dio.get<dynamic>(
        path,
        queryParameters: query,
        options: Options(headers: headers),
      );

      final code = response.statusCode ?? 0;
      if (code < 200 || code >= 300) {
        throw UembApiException('HTTP $code', statusCode: code);
      }
      return response.data;
    } on DioException catch (e) {
      if (await _recoverSession(e, retried: retried)) {
        return _getJson(path, query: query, retried: true);
      }
      throw await translateDioError(e);
    }
  }

  /// Turns a Dio transport failure into something a screen can say out loud.
  ///
  /// Dio's own `message` for a timeout is a sentence about `connectTimeout`
  /// and a URL — true, but not an instruction. A timeout and a dropped network
  /// ask the user for different things, so they become different exceptions;
  /// everything else (refused, DNS failure, a non-2xx that slipped past
  /// `validateStatus`) keeps its server-side detail.
  @visibleForTesting
  Future<Exception> translateDioError(DioException e) async {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        debugPrint('[UembApi] ✖ ${e.requestOptions.path} timed out after '
            '${config.httpTimeoutSec}s (${e.type.name}).');
        return NetworkUnavailableException.timedOut;

      case DioExceptionType.connectionError:
        // The socket never opened. Most often the network dropped between the
        // pre-flight check above and this request, so re-ask rather than
        // blaming a server we never reached.
        if (!await ConnectivityService.instance.isOnline()) {
          debugPrint('[UembApi] ✖ ${e.requestOptions.path} failed — '
              'network dropped mid-request.');
          return NetworkUnavailableException.offline;
        }
        return UembApiException(
          e.message ?? 'Could not reach the server',
          statusCode: e.response?.statusCode,
        );

      default:
        return UembApiException(
          e.message ?? 'Request failed',
          statusCode: e.response?.statusCode,
        );
    }
  }

  String _resolve(String path, Map<String, dynamic>? query) {
    final base = '${config.baseUrl}$path';
    if (query == null || query.isEmpty) return base;
    final qs = query.entries
        .map(
          (e) =>
              '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent('${e.value}')}',
        )
        .join('&');
    return '$base?$qs';
  }

  Map<String, dynamic> _asMap(Object? data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return data.cast<String, dynamic>();
    if (data is String && data.isNotEmpty) {
      final decoded = jsonDecode(data);
      if (decoded is Map) return decoded.cast<String, dynamic>();
    }
    throw const UembApiException('Unexpected response shape');
  }
}

/// Raised when the device or profile id a screen needs could not be resolved —
/// the handoff did not return one and the DPC pushed none either.
///
/// [toString] is the message verbatim (no exception-class prefix) because the
/// error views render it straight to the user.
class DeviceIdentityException implements Exception {
  const DeviceIdentityException(
    this.title,
    this.message, {
    this.pending = false,
  });

  /// Short headline for the error view — a missing id is not a network fault,
  /// so screens show this instead of their generic "could not load" title.
  final String title;

  final String message;

  /// True when nothing is broken yet: the console simply has not finished
  /// registering this device, which it does on its own within about a minute of
  /// enrollment.
  ///
  /// It is the difference between a fault and a wait, and the two deserve
  /// different screens. The first launch after enrollment reliably lands here,
  /// so a red "could not load" is the first thing a new user would see on a
  /// device that is working exactly as designed. Screens read this flag and
  /// show the waiting state instead, which keeps retrying by itself. See
  /// `ErrorPresentation.view`.
  final bool pending;

  /// The device is not yet registered with the console.
  static const DeviceIdentityException noDeviceId = DeviceIdentityException(
    'Device not registered yet',
    "This device isn't registered with the management console yet. "
        'It registers automatically once enrollment finishes, pull to refresh '
        'in a moment, or contact your IT administrator if this keeps happening.',
    pending: true,
  );

  /// No session token yet, so an authenticated call cannot be attempted.
  static const DeviceIdentityException noSession = DeviceIdentityException(
    'Secure session not established',
    "This device hasn't completed its secure handshake with the management "
        'server, so its details cannot be loaded yet. Pull to refresh to try '
        'again, or contact your IT administrator if this keeps happening.',
    pending: true,
  );

  /// The console answered, and this device is not in the answer yet.
  ///
  /// Distinct from [noDeviceId]: an id *was* resolved, so the handoff worked;
  /// the console's own record for it has simply not materialised. Same wait,
  /// same automatic recovery.
  static const DeviceIdentityException notListedYet = DeviceIdentityException(
    'Device not listed yet',
    'The management console has no record for this device yet. It appears '
        'shortly after enrollment finishes.',
    pending: true,
  );

  /// The device record named no employee, and none was pushed.
  ///
  /// Not [pending]: the summary has already loaded by the time this is thrown,
  /// so no amount of waiting adds a user to it.
  static const DeviceIdentityException noUserId = DeviceIdentityException(
    'No account linked',
    'This device is not linked to a user account in the management console. '
        'Your IT administrator can assign one.',
  );

  /// The deployment does not expose the Keycloak user endpoint.
  static const DeviceIdentityException noUserEndpoint = DeviceIdentityException(
    'Account details unavailable',
    'This deployment does not publish account details to the app.',
  );

  /// The device is known, but no management profile is attached to it.
  ///
  /// Not [pending]: this one waits on a person, not on a sync.
  static const DeviceIdentityException noProfileId = DeviceIdentityException(
    'No profile assigned',
    'No management profile is assigned to this device yet. '
        'Your IT administrator needs to assign one before policy details can be '
        'shown here.',
  );

  @override
  String toString() => message;
}

/// Raised when a UEM API call fails or returns a non-2xx status.
class UembApiException implements Exception {
  const UembApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => statusCode != null
      ? 'UembApiException($statusCode): $message'
      : 'UembApiException: $message';
}
