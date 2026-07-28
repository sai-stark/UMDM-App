import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';
import 'package:cdot_security/cdot_security.dart';
import '../config/app_config.dart';
import '../config/constants.dart';
import '../models/geo_payload.dart';
import 'clock_sync_service.dart';
import 'connectivity_service.dart';
import 'device_service.dart';
import 'dpop_proof_log.dart';
import 'location_service.dart';
import 'location_spoof_detector.dart';
import 'network_log_interceptor.dart';
import 'network_log_service.dart';

enum PostResult { success, retryExhausted, configError, unauthorized, offline }

/// Assembles the JSON payload and POSTs it to the MDM backend with
/// RFC 9449 DPoP constraint verification and exponential-backoff retry logic.
class PayloadService {
  final AppConfig config;

  PayloadService(this.config);

  // In-memory session tokens
  static String? _accessToken;
  static String? _refreshToken;
  static bool _sessionExpired = false;
  static DateTime? _lastRequestTime;
  static VoidCallback? onSessionExpired;

  // Session facts returned alongside the tokens by the handoff.
  static String? _deviceId;
  static String? _agentId;
  static int? _expiresInSec;
  static String? _tokenType;
  static String? _dpopPublicKeyHash;

  // Serialises overlapping handshake runs (e.g. startup bootstrap racing with
  // a lazy telemetry post that also needs a token). Late callers await the
  // run already under way instead of starting a second one — or, worse,
  // giving up and proceeding without a token.
  static Future<bool>? _handoffInFlight;

  static String? get accessToken => _accessToken;
  static String? get refreshToken => _refreshToken;
  static bool get isSessionExpired => _sessionExpired;
  static DateTime? get lastRequestTime => _lastRequestTime;

  /// Backend UUID of this device, as returned by the handoff. Null until the
  /// handshake completes; callers fall back to `AppConfig.deviceId`.
  static String? get deviceId =>
      (_deviceId != null && _deviceId!.isNotEmpty) ? _deviceId : null;

  /// The `agentId` presented in the most recent handoff.
  static String? get agentId => _agentId;

  /// Access-token lifetime advertised by the handoff, in seconds.
  static int? get expiresInSec => _expiresInSec;

  /// Token scheme advertised by the handoff — always `DPoP`.
  static String? get tokenType => _tokenType;

  /// Thumbprint of the DPoP key the issued tokens are bound to, as reported
  /// by the server and verified against the local key before the tokens were
  /// accepted.
  static String? get dpopPublicKeyHash => _dpopPublicKeyHash;

  static void updateLastRequestTime() {
    _lastRequestTime = DateTime.now();
  }

  static void resetSession() {
    _accessToken = null;
    _refreshToken = null;
    _sessionExpired = false;
    _lastRequestTime = null;
    _deviceId = null;
    _agentId = null;
    _expiresInSec = null;
    _tokenType = null;
    _dpopPublicKeyHash = null;
  }

  /// Runs the post-enrollment agent handshake — Phases 3 → 4 → 5 of the
  /// zero-trust enrollment sequence — and stores the resulting DPoP-bound
  /// session tokens. Returns true when the handoff succeeds.
  ///
  ///   Phase 3  Hardware key generation & state publishing
  ///            (DPoP keypair, agentId, Keyed App State event → step 11)
  ///   Phase 4  Cryptographic payload assembly (nonce + Play Integrity token)
  ///   Phase 5  Hardened handoff & DPoP token binding (POST /agent/handoff)
  ///
  /// Each step is logged with a `[Handshake]` prefix so the whole sequence can
  /// be followed in `flutter logs` / logcat.
  ///
  /// Concurrency-safe: a second caller arriving mid-handshake joins the run
  /// already in flight and gets its result, so nothing proceeds tokenless just
  /// because it asked while the first handshake was still going.
  Future<bool> performHandoff() {
    final inFlight = _handoffInFlight;
    if (inFlight != null) {
      debugPrint('[Handshake] Handoff already in progress — awaiting it instead of starting a second run.');
      return inFlight;
    }
    final run = _runHandoff();
    _handoffInFlight = run;
    // Cleared here rather than in a `finally` inside the run: `whenComplete`
    // is always scheduled asynchronously, so it can never fire before the
    // assignment above. The identity check keeps a finishing run from
    // clearing a newer one.
    run.whenComplete(() {
      if (identical(_handoffInFlight, run)) _handoffInFlight = null;
    });
    return run;
  }

  Future<bool> _runHandoff() async {
    final elapsed = Stopwatch()..start();
    String at() => '+${elapsed.elapsedMilliseconds}ms';
    try {
      debugPrint('[Handshake] ════════════════════════════════════════════');
      debugPrint('[Handshake] 🚀 Post-enrollment agent handshake started');

      // Nothing below this line works without a network path, and Phases 3–4
      // (keystore, Play Integrity) would all run before Phase 5 discovered
      // that. Bail here so an offline device fails in milliseconds instead of
      // grinding through key generation and then sitting on a connect timeout.
      if (!await ConnectivityService.instance.isOnline()) {
        debugPrint('[Handshake] ✖ Aborted — device is offline. Connect to '
            'Wi-Fi or mobile data, then retry.');
        debugPrint('[Handshake] ════════════════════════════════════════════');
        return false;
      }

      // The effective configuration, so a failed handshake can be read back
      // against what was actually pushed rather than what was assumed.
      debugPrint('[Handshake] Config: base_url=${config.baseUrl}  '
          'source=${config.isUsingDefaults ? "defaults" : "MDM managed config"}');
      debugPrint('[Handshake] Config: agent_handoff_path=${config.agentHandoffPath}  '
          '→ ${config.agentHandoffUrl}');
      debugPrint('[Handshake] Config: dpop_htm=${config.dpopHtm ?? "(from request)"}  '
          'dpop_htu=${config.dpopHtu ?? "(from request)"}');
      debugPrint('[Handshake] Config: increment_iat=${config.incrementIat}s  '
          'decrement_iat=${config.decrementIat}s  '
          'timeout=${config.httpTimeoutSec}s');
      debugPrint('[Handshake] Clock : device=${DateTime.now().toUtc().toIso8601String()}  '
          '${ServerClock.instance}');

      // ── Phase 3: Hardware Key Generation & State Publishing ─────────────
      debugPrint('[Handshake] ── Phase 3: Hardware Key Generation & State Publishing ── (${at()})');
      final keystore = KeystoreService();
      const keyAlias = AppConstants.dpopKeyAlias;

      // 3.1  Hardware-backed DPoP keypair (Android Keystore).
      final exists = await keystore.keyExists(keyAlias);
      if (!exists) {
        await keystore.generateKeypair(alias: keyAlias);
        debugPrint('[Handshake] [Phase 3] ✔ Generated DPoP keypair in hardware keystore (alias=$keyAlias).');
      } else {
        debugPrint('[Handshake] [Phase 3] ✔ Reusing existing DPoP keypair (alias=$keyAlias).');
      }
      final jwk = await keystore.getPublicJwk(keyAlias);
      debugPrint('[Handshake] [Phase 3] ✔ DPoP public JWK ready: ${jwk.toJson()}');
      debugPrint('[Handshake] [Phase 3] ✔ JWK thumbprint (RFC 7638) = ${jwk.thumbprint}');

      // 3.2  Mint the agentId. Seed it with the device SSAID so the id is
      //      stable across uninstall/reinstall (same signing key); falls back
      //      to a random uuid4 if the platform id is unavailable.
      final deviceId = await DeviceService().androidId();
      final agentId = AgentIdFactory().issue(deviceId: deviceId);
      debugPrint('[Handshake] [Phase 3] ✔ Minted agentId=${agentId.id} (ttl=${agentId.ttl.inMinutes}m).');

      // 3.3  Publish the Keyed App State event (diagram step 11). Best-effort:
      //      surfaces the uuid to the DPC → APPLICATION_REPORT → starts the
      //      backend's 3-minute handoff TTL. Never blocks the handoff.
      try {
        final published = await AppStateReporter().publishAgentId(agentId.id);
        debugPrint('[Handshake] [Phase 3] ✔ Published Keyed App State event (agentId) → shipped=$published.');
      } catch (e) {
        debugPrint('[Handshake] [Phase 3] ⚠ Keyed App State publish skipped (no DPC?): $e');
      }

      // ── Phase 4: Cryptographic Payload Assembly ─────────────────────────
      debugPrint('[Handshake] ── Phase 4: Cryptographic Payload Assembly ── (${at()})');

      // 4.1  Derive the nonce = base64url(sha256(agentId || timestamp)).
      final integrityNonce = NonceBuilder().build(agentId);
      debugPrint('[Handshake] [Phase 4] ✔ Derived nonce=${integrityNonce.value} from "${integrityNonce.derivationInput}".');

      // 4.2  Request the Play Integrity token (App Check).
      String? integrityToken;
      try {
        integrityToken = await FirebaseAppCheck.instance.getToken(false);
        debugPrint('[Handshake] [Phase 4] ✔ Received Play Integrity token (len=${integrityToken?.length ?? 0}).');
      } catch (e) {
        debugPrint('[Handshake] [Phase 4] ⚠ Integrity token unavailable, using debug placeholder: $e');
        integrityToken = 'debug_attestation_placeholder';
      }

      // ── Phase 5: Hardened Handoff & Token Binding ───────────────────────
      debugPrint('[Handshake] ── Phase 5: Hardened Handoff & Token Binding ── (${at()})');
      final dio = Dio(
        BaseOptions(
          connectTimeout: config.httpTimeout,
          receiveTimeout: config.httpTimeout,
          // Read the server's own words on why it refused. Without this Dio
          // throws before the body — and the reason the proof was rejected is
          // in the body.
          validateStatus: (_) => true,
        ),
      )..interceptors.add(NetworkLogInterceptor());
      final handoffUrl = config.agentHandoffUrl;

      // 5.0  Resolve the time the proof will be stamped with. A DPoP proof is
      //      rejected when its `iat` sits outside the server's acceptance
      //      window, and a device whose clock has drifted signs proofs that
      //      look perfectly valid locally and are refused every time. NTP
      //      first, then the backend's time endpoint, then the device clock —
      //      see [ClockSyncService]. A no-op when the clock was already
      //      resolved recently, so this costs nothing on the common path.
      await ClockSyncService.ensureSynced(config);
      debugPrint('[Handshake] [Phase 5] Clock: ${ClockSyncService.describe()}  (${at()})');

      // 5.1  Prove possession of the keystore key the tokens will be bound to:
      //      an ES256 `dpop+jwt` over (htm, htu) of this very request, carrying
      //      the same public JWK sent in the body. No `ath` — there is no
      //      access token yet — and no server nonce, this being the first call.
      Future<String> signProof({String? nonce}) => DpopProofBuilder(
            keystore: keystore,
            keyAlias: keyAlias,
            htm: config.dpopHtm,
            htu: config.dpopHtu,
            incrementIat: config.incrementIat,
            decrementIat: config.decrementIat,
            onProofSigned: dpopProofLogger(
              config,
              tag: '[Handshake] [Phase 5]',
              request: 'POST $handoffUrl',
            ),
          ).build(
            httpMethod: 'POST',
            uri: Uri.parse(handoffUrl),
            nonce: nonce,
          );

      var dpopProof = await signProof();
      debugPrint('[Handshake] [Phase 5] ✔ Signed DPoP proof for POST $handoffUrl (len=${dpopProof.length}).');

      Map<String, Object> bodyWith(String proof) => {
            'agentId': agentId.id,
            'nonce': integrityNonce.value,
            'integrityToken': integrityToken ?? 'debug_attestation_placeholder',
            'dpopPublicKeyJwk': jwk.toJson(),
            'dpopProof': proof,
          };

      var payload = bodyWith(dpopProof);

      // 5.2  POST the hardened handoff payload.
      debugPrint('[Handshake] [Phase 5] → POST $handoffUrl  (${at()})');
      debugPrint('[Handshake] [Phase 5] → body.agentId          = ${agentId.id}');
      debugPrint('[Handshake] [Phase 5] → body.nonce            = ${integrityNonce.value}');
      debugPrint('[Handshake] [Phase 5] → body.integrityToken   = len=${payload['integrityToken']!.toString().length}');
      debugPrint('[Handshake] [Phase 5] → body.dpopPublicKeyJwk = ${jsonEncode(jwk.toJson())}');
      debugPrint('[Handshake] [Phase 5] → body.dpopProof        = len=${dpopProof.length}');
      debugPrint('[Handshake] [Phase 5] → full body=${jsonEncode(payload)}');
      var response = await dio.post<dynamic>(handoffUrl, data: payload);
      _logHandoffResponse(response, at);

      // 5.3  Up to two remediation rounds when the server refuses. Each round
      //      applies whatever remedies the last response made available and
      //      re-signs, so a rejection that needs both a nonce and a different
      //      clock does not cost two whole handshakes to work out:
      //
      //        • the server nonce, whenever one is offered, and
      //        • the server's own clock, when the proof was stamped from NTP.
      //
      //      The second is the one that is easy to get wrong. NTP can be
      //      keeping perfect time and still be refused: `iat` is judged
      //      against Keycloak's clock, not against true time, and the two are
      //      observed to disagree. So when a proof is rejected, stop arguing
      //      about what time it is and ask the server.
      String? nonce;
      var triedServerClock = false;

      for (var round = 0; round < 2 && !_isHandoffSuccess(response); round++) {
        final remedies = <String>[];

        final offered = response.headers.value('DPoP-Nonce');
        if (offered != null && offered.isNotEmpty && offered != nonce) {
          nonce = offered;
          remedies.add('server nonce');
        }

        if (!triedServerClock && ClockSyncService.isStampedFromNtp) {
          triedServerClock = true;
          if (await ClockSyncService.fallBackToTimeApi(config)) {
            remedies.add("Keycloak's clock");
          }
        }

        if (remedies.isEmpty) {
          debugPrint('[Handshake] [Phase 5] ⚠ HTTP ${response.statusCode} and '
              'nothing left to change — not retrying.');
          break;
        }

        final challenge = _proofChallenge(response);
        debugPrint('[Handshake] [Phase 5] ⚠ Handoff refused with HTTP '
            '${response.statusCode}${challenge == null ? "" : ": $challenge"}');
        debugPrint('[Handshake] [Phase 5] ⚠ DPoP-Nonce=${nonce ?? "(none offered)"}  '
            '${ServerClock.instance}');
        debugPrint('[Handshake] [Phase 5] ↻ Re-signing with ${remedies.join(" + ")} '
            'and retrying (round ${round + 1} of 2)…');

        dpopProof = await signProof(nonce: nonce);
        payload = bodyWith(dpopProof);
        response = await dio.post<dynamic>(handoffUrl, data: payload);
        _logHandoffResponse(response, at);
      }

      if (_isHandoffSuccess(response)) {
        // AgentHandoffResponse — every field optional per the spec, so a
        // missing one degrades rather than throws.
        final data = _asMap(response.data);
        final keyHash = _str(data, 'dpopPublicKeyHash');

        // 5.2  Verify the binding before trusting the tokens. The server
        //      reports the thumbprint of the key it bound them to; if that is
        //      not the key sitting in our keystore, something between us
        //      substituted its own — tokens we could never prove possession
        //      of anyway. Refuse them rather than start a session on a
        //      credential we cannot use.
        if (keyHash != null && !jwk.matchesThumbprint(keyHash)) {
          debugPrint('[Handshake] [Phase 5] ❌ dpopPublicKeyHash mismatch — '
              'server bound tokens to "$keyHash", local key is "${jwk.thumbprint}". '
              'Discarding tokens (possible interception or key substitution).');
          resetSession();
          return false;
        }

        _accessToken = _str(data, 'accessToken');
        _refreshToken = _str(data, 'refreshToken');
        _expiresInSec = (data['expiresIn'] as num?)?.toInt();
        _tokenType = _str(data, 'tokenType') ?? 'DPoP';
        _dpopPublicKeyHash = keyHash;
        _deviceId = _str(data, 'deviceId');
        _agentId = agentId.id;
        _sessionExpired = false;
        updateLastRequestTime();
        debugPrint(
          keyHash != null
              ? '[Handshake] [Phase 5] ✔ Key binding verified — tokens bound to our keystore key.'
              : '[Handshake] [Phase 5] ⚠ Response carried no dpopPublicKeyHash — binding unverified.',
        );
        debugPrint('[Handshake] [Phase 5] ✔ Received $_tokenType-bound session tokens '
            '(access+refresh, expiresIn=${_expiresInSec ?? "?"}s).');
        // 5.3  The deviceId drives every subsequent UEM console call — the
        //      detailed device summary, and the profile id it carries.
        debugPrint(
          _deviceId != null
              ? '[Handshake] [Phase 5] ✔ Resolved deviceId=$_deviceId from handoff.'
              : '[Handshake] [Phase 5] ⚠ Handoff returned no deviceId — console calls fall back to config.',
        );
        debugPrint('[Handshake] 🎉 Handshake complete in ${at()}.');
        debugPrint('[Handshake] ════════════════════════════════════════════');
        return true;
      }

      debugPrint('[Handshake] [Phase 5] ❌ Handoff returned HTTP ${response.statusCode} — no session established.');
      debugPrint('[Handshake] ════════════════════════════════════════════');
      return false;
    } on DioException catch (e) {
      // Split out from the generic catch: for a transport failure the status
      // and server body are the whole diagnosis, and DioException.toString()
      // drops the body.
      debugPrint('[Handshake] ❌ Handoff request failed after ${at()}: ${e.type.name} — ${e.message}');
      debugPrint('[Handshake] ❌ HTTP ${e.response?.statusCode ?? "(no response)"} '
          'body=${e.response?.data ?? "(none)"}');
      debugPrint('[Handshake] ════════════════════════════════════════════');
      return false;
    } catch (e, stack) {
      debugPrint('[Handshake] ❌ Handshake failed after ${at()}: $e');
      debugPrint('[Handshake] ❌ $stack');
      debugPrint('[Handshake] ════════════════════════════════════════════');
      return false;
    }
  }

  static bool _isHandoffSuccess(Response<dynamic> response) =>
      response.statusCode == 200 || response.statusCode == 201;

  static void _logHandoffResponse(
    Response<dynamic> response,
    String Function() at,
  ) {
    debugPrint('[Handshake] [Phase 5] ← HTTP ${response.statusCode} in ${at()}');
    debugPrint('[Handshake] [Phase 5] ← headers: DPoP-Nonce=${response.headers.value("DPoP-Nonce") ?? "(none)"}  '
        'Date=${response.headers.value("date") ?? "(none)"}  '
        'WWW-Authenticate=${response.headers.value("www-authenticate") ?? "(none)"}');
    debugPrint('[Handshake] [Phase 5] ← body: ${jsonEncode(response.data)}');
  }

  /// The server's stated reason for refusing the proof, or null when the
  /// response is not a proof rejection. Keycloak answers `use_dpop_nonce` /
  /// `invalid_dpop_proof` in either the body or `WWW-Authenticate`, depending
  /// on the endpoint.
  static String? _proofChallenge(Response<dynamic> response) {
    final code = response.statusCode ?? 0;
    if (code != 400 && code != 401) return null;

    final auth = response.headers.value('www-authenticate') ?? '';
    final body = response.data;
    final bodyText = body is String ? body : jsonEncode(body);
    final haystack = '$auth $bodyText'.toLowerCase();

    for (final reason in const ['use_dpop_nonce', 'invalid_dpop_proof']) {
      if (haystack.contains(reason)) return '$reason (HTTP $code)';
    }
    return null;
  }

  /// Reads a string field out of a decoded JSON map, treating empty strings
  /// as absent.
  static String? _str(Map<String, dynamic> json, String key) {
    final value = json[key];
    return (value is String && value.isNotEmpty) ? value : null;
  }

  static Map<String, dynamic> _asMap(Object? data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return data.cast<String, dynamic>();
    if (data is String && data.isNotEmpty) {
      final decoded = jsonDecode(data);
      if (decoded is Map) return decoded.cast<String, dynamic>();
    }
    return const {};
  }

  /// Build the telemetry body: where the device is, and when.
  ///
  /// Location only. Hardware, OS, battery and storage are not sent — the
  /// backend already holds those on the device record it serves back through
  /// the detailed device summary.
  ///
  /// The `agentId` is the identity the backend keys the record on. It comes
  /// from the completed handoff, so it is null here whenever the payload is
  /// assembled before the handshake finishes — [post] fills it from the live
  /// session after awaiting that handshake, and serialises only then.
  ///
  /// [locationStatus] is always reported. When it is anything but `granted`
  /// there is no [geo] to send, and the payload says why rather than going out
  /// silently short of a location. `spoof_detected` is that same contract for a
  /// fix the detector refused: the coordinates are withheld, and [spoofReport]
  /// carries the evidence.
  ///
  /// [spoofReport] is top-level rather than nested inside `geoData`, because it
  /// describes the device's environment, not the coordinates — and it is most
  /// important exactly when there is no `geoData` to nest it in.
  Map<String, dynamic> buildPayload({
    required GeoData? geo,
    required LocationPermissionStatus locationStatus,
    SpoofReport? spoofReport,
  }) {
    final now = DateTime.now().toUtc();

    final payload = <String, dynamic>{
      'agentId': _agentId,
      'timestamp': now.toIso8601String(),
      'locationStatus': locationStatus.wireName,
      'locationTimestamp': geo?.locationTimestamp.toUtc().toIso8601String(),
    };

    if (geo != null) {
      payload['geoData'] = geo.toJson();
    }

    final report = spoofReport ?? geo?.spoofReport;
    if (report != null) {
      payload['spoofReport'] = report.toJson();
    }

    return payload;
  }

  /// POST [payload] to the configured backend with DPoP interceptor protection.
  ///
  /// The session is established *before* the body is serialised. `agentId` is
  /// the identity the backend keys the record on and is only known once the
  /// handoff completes, so a body frozen ahead of the handshake would carry a
  /// null there — encoding after it is what keeps the field real.
  Future<PostResult> post(Map<String, dynamic> payload) async {
    final logger = NetworkLogService.instance;
    final telemetryUrl = config.agentTelemetryUrl;

    // No network path — so the handshake below would fail, and each of the
    // `retry_count` attempts after it would burn a full connect timeout plus a
    // back-off before agreeing. Record the un-sent payload and return now; the
    // tracking loop will simply post again on its next tick.
    if (!await ConnectivityService.instance.isOnline()) {
      final logId = logger.beginCall(
        method: 'POST',
        url: telemetryUrl,
        requestHeaders: const {
          'Content-Type': 'application/json; charset=utf-8',
        },
        requestBody: jsonEncode(payload),
      );
      logger.failCall(
        id: logId,
        error: 'Not sent — device is offline (no network connection).',
        duration: Duration.zero,
      );
      debugPrint('[PayloadService] ❌ Payload NOT sent: device is offline.');
      return PostResult.offline;
    }

    // Establish the session first. Callers assemble their payload up front, so
    // at this point `agentId` may still be the null that `buildPayload` saw.
    if (_accessToken == null) {
      final success = await performHandoff();
      if (!success) {
        // Record the un-sent payload so it still shows up in the debug
        // Network Logs screen, flagged with why it never left the device.
        final logId = logger.beginCall(
          method: 'POST',
          url: telemetryUrl,
          requestHeaders: const {'Content-Type': 'application/json; charset=utf-8'},
          requestBody: jsonEncode(payload),
        );
        logger.failCall(
          id: logId,
          error: 'Not sent — agent handoff failed, no access token.',
          duration: Duration.zero,
        );
        debugPrint('[PayloadService] ❌ Payload NOT sent: handoff failed (no access token).');
        return PostResult.configError;
      }
    }

    // Now that the handoff has run, re-read the identity it minted. This is a
    // read of current state, not a patch of a stale one: whether the handshake
    // happened just above, or in the startup bootstrap this call waited on,
    // `_agentId` is only correct to read after that await.
    payload['agentId'] = _agentId;

    // The proofs below are stamped with `iat`, and a session that has been up
    // for hours has had hours to drift. Re-resolves only once the held sample
    // has aged out; otherwise this returns immediately.
    await ClockSyncService.ensureSynced(config);

    // Serialise once, here — every log line and every retry below shares this
    // string, so what the debug console and the Network Logs screen show is
    // byte-for-byte what goes on the wire.
    final body = jsonEncode(payload);
    debugPrint('[PayloadService] Telemetry payload → POST $telemetryUrl  body=$body');

    final headers = {
      'Content-Type': 'application/json; charset=utf-8',
    };

    // Setup Dio client configured with Keystore DPoP interceptor
    final dio = Dio(BaseOptions(
      connectTimeout: config.httpTimeout,
      receiveTimeout: config.httpTimeout,
    ),);
    
    final keystore = KeystoreService();
    final proofBuilder = DpopProofBuilder(
      keystore: keystore,
      keyAlias: AppConstants.dpopKeyAlias,
      htm: config.dpopHtm,
      htu: config.dpopHtu,
      incrementIat: config.incrementIat,
      decrementIat: config.decrementIat,
      onProofSigned: dpopProofLogger(
        config,
        tag: '[Telemetry]',
        request: 'POST $telemetryUrl',
      ),
    );
    final nonceCache = DpopNonceCache();
    
    dio.interceptors.add(DpopInterceptor(
      dio: dio,
      proofBuilder: proofBuilder,
      nonceCache: nonceCache,
      accessTokenProvider: () async => _accessToken,
      onProofRejected: ClockSyncService.retryHook(config),
    ),);
    // Added after the DPoP interceptor so it logs the Authorization/DPoP
    // headers that interceptor injects; mirrors the post into Network Logs.
    dio.interceptors.add(NetworkLogInterceptor());

    // Each attempt is a distinct `dio.post`, so the NetworkLogInterceptor on
    // `dio` records each round trip in the Network Logs screen on its own.
    for (int attempt = 0; attempt <= config.retryCount; attempt++) {
      try {
        debugPrint('[PayloadService] Posting Telemetry with DPoP protection to: $telemetryUrl');
        final response = await dio.post<dynamic>(
          telemetryUrl,
          data: payload,
          options: Options(
            headers: headers,
            extra: {'networkLogAttempt': attempt},
          ),
        );

        if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
          updateLastRequestTime();
          return PostResult.success;
        }

        if (response.statusCode == 401) {
          _sessionExpired = true;
          onSessionExpired?.call();
          return PostResult.unauthorized;
        }

        if (response.statusCode != null && response.statusCode! >= 400 && response.statusCode! < 500) {
          return PostResult.retryExhausted;
        }

        if (attempt < config.retryCount) {
          await _backoffDelay(attempt);
        }
      } on DioException catch (e) {
        final statusCode = e.response?.statusCode;

        if (statusCode == 401) {
          _sessionExpired = true;
          debugPrint('[PayloadService] ❌ Telemetry rejected with 401 (Session expired!)');
          onSessionExpired?.call();
          return PostResult.unauthorized;
        }

        // The network went away mid-loop. Every remaining attempt would fail
        // the same way after a full timeout, so stop rather than back off.
        if (e.type == DioExceptionType.connectionError &&
            !await ConnectivityService.instance.isOnline()) {
          debugPrint('[PayloadService] ❌ Telemetry aborted: network dropped '
              'mid-post (attempt $attempt).');
          return PostResult.offline;
        }

        if (attempt < config.retryCount) {
          await _backoffDelay(attempt);
        }
      } catch (e) {
        debugPrint('[PayloadService] ❌ Telemetry post failed: $e');
        if (attempt < config.retryCount) {
          await _backoffDelay(attempt);
        }
      }
    }

    return PostResult.retryExhausted;
  }

  Future<void> _backoffDelay(int attempt) {
    final delays = AppConstants.retryDelays;
    final delay = attempt < delays.length
        ? delays[attempt]
        : delays.last;
    return Future.delayed(delay);
  }
}
