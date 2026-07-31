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

  /// When the held access token stops being usable, measured against the device
  /// clock from the moment the token arrived. Null when the server stated no
  /// lifetime — then a 401 is the only honest signal that it has lapsed, and
  /// inventing an expiry would only throw away a token that still works.
  static DateTime? _expiresAt;

  // Serialises overlapping session runs (e.g. startup bootstrap racing with
  // a lazy telemetry post that also needs a token). Late callers await the
  // run already under way instead of starting a second one — or, worse,
  // giving up and proceeding without a token.
  static Future<bool>? _sessionInFlight;

  static String? get accessToken => _accessToken;
  static String? get refreshToken => _refreshToken;
  static bool get isSessionExpired => _sessionExpired;
  static DateTime? get lastRequestTime => _lastRequestTime;

  /// When the held access token lapses, or null when none is held or the
  /// server stated no lifetime.
  static DateTime? get expiresAt => _accessToken == null ? null : _expiresAt;

  /// Whether the token in hand can still be used.
  ///
  /// This is what keeps the handoff off the hot path. Establishing a session
  /// costs a hardware signature, a Play Integrity round trip and a server-side
  /// TTL the console starts on receipt; running one per screen refresh spends
  /// all of that to arrive back at a token we were already holding.
  static bool get hasLiveSession {
    if (_accessToken == null || _sessionExpired) return false;
    final expiry = _expiresAt;
    return expiry == null || DateTime.now().isBefore(expiry);
  }

  /// What is left of the current token's life. Null when nothing is held, or
  /// when the server stated no lifetime to count down from.
  static Duration? get sessionRemaining {
    final expiry = expiresAt;
    if (expiry == null) return null;
    final left = expiry.difference(DateTime.now());
    return left.isNegative ? Duration.zero : left;
  }

  /// Re-establish this far ahead of the stated expiry, so a token cannot lapse
  /// in the gap between the check here and the server reading it. Small in
  /// absolute terms because these tokens are short-lived (two minutes in this
  /// deployment), and never more than a quarter of the lifetime — a guard wider
  /// than the token would make every session look expired on arrival.
  static Duration _guardFor(int lifetimeSec) {
    final quarter = lifetimeSec ~/ 4;
    return Duration(seconds: quarter < 10 ? quarter : 10);
  }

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
    _expiresAt = null;
    _tokenType = null;
    _dpopPublicKeyHash = null;
  }

  /// Establishes a usable session, doing the least that will produce one:
  ///
  ///   1. the token already held, while it has not expired — no request at all;
  ///   2. the refresh endpoint, when the deployment has one and a refresh token
  ///      is held;
  ///   3. the full handoff.
  ///
  /// This is the only entry point callers should use. Every screen refresh, every
  /// retry and every telemetry tick passes through here, and all but the first
  /// of them should cost nothing.
  ///
  /// [force] skips step 1, for a caller the server has just told that the token
  /// it holds is no longer accepted.
  ///
  /// Concurrency-safe: a second caller arriving mid-run joins the run already in
  /// flight and gets its result, so nothing proceeds tokenless just because it
  /// asked while the first was still going.
  Future<bool> ensureSession({bool force = false}) {
    if (!force && hasLiveSession) {
      debugPrint('[Session] ✔ Reusing the access token already held '
          '(${_remainingLabel()}) — no handoff needed.');
      return Future<bool>.value(true);
    }

    final inFlight = _sessionInFlight;
    if (inFlight != null) {
      debugPrint('[Session] A session run is already in progress — awaiting it '
          'instead of starting a second one.');
      return inFlight;
    }

    final run = _establishSession(force: force);
    _sessionInFlight = run;
    // Cleared here rather than in a `finally` inside the run: `whenComplete`
    // is always scheduled asynchronously, so it can never fire before the
    // assignment above. The identity check keeps a finishing run from
    // clearing a newer one.
    run.whenComplete(() {
      if (identical(_sessionInFlight, run)) _sessionInFlight = null;
    });
    return run;
  }

  Future<bool> _establishSession({required bool force}) async {
    // Re-checked inside the run: two callers can both miss the fast path above
    // before either of them starts, and the second must not spend a second
    // handoff on a session the first just established.
    if (!force && hasLiveSession) return true;

    if (_accessToken != null) {
      final why = _sessionExpired
          ? 'was refused and the session marked expired'
          : force
              ? 'was rejected by the server'
              : 'has expired (${_expiresInSec ?? "?"}s lifetime)';
      debugPrint('[Session] Held token $why — re-establishing.');
    }

    if (await _refreshSession()) return true;
    return _runHandoff();
  }

  static String _remainingLabel() {
    final left = sessionRemaining;
    if (left == null) return 'no stated lifetime';
    return 'expires in ${left.inSeconds}s';
  }

  /// Trades the refresh token for a new access token, skipping the attestation
  /// and key-publishing phases a full handoff needs.
  ///
  /// Returns false — quietly, and without disturbing what is held — whenever
  /// refreshing is not on the table: no refresh token, no endpoint configured
  /// (this deployment has not shipped one yet), or no network. The caller falls
  /// through to the full handoff, which logs the real diagnosis.
  Future<bool> _refreshSession() async {
    final refreshToken = _refreshToken;
    final url = config.agentRefreshUrl;
    if (refreshToken == null || url == null) {
      debugPrint('[Session] Refresh skipped — ${refreshToken == null ? "no refresh token held" : "no agent_refresh_path configured"}.');
      return false;
    }

    if (!await ConnectivityService.instance.isOnline()) {
      debugPrint('[Session] Refresh skipped — device is offline.');
      return false;
    }

    try {
      // The proof below is stamped with `iat`, judged against the server's
      // clock. A no-op when the clock was resolved recently.
      await ClockSyncService.ensureSynced(config);

      final keystore = KeystoreService();
      const keyAlias = AppConstants.dpopKeyAlias;
      final jwk = await keystore.getPublicJwk(keyAlias);

      final dio = Dio(
        BaseOptions(
          connectTimeout: config.httpTimeout,
          receiveTimeout: config.httpTimeout,
          // Read the server's own words on why it refused, as the handoff does.
          validateStatus: (_) => true,
        ),
      )..interceptors.add(NetworkLogInterceptor());

      // No `ath` claim: the access token being replaced is the one that stopped
      // being accepted, and this grant is proven by the key, not by it.
      Future<String> signProof({String? nonce}) => DpopProofBuilder(
            keystore: keystore,
            keyAlias: keyAlias,
            htm: config.dpopHtm,
            htu: config.dpopHtu,
            incrementIat: config.incrementIat,
            decrementIat: config.decrementIat,
            onProofSigned: dpopProofLogger(
              config,
              tag: '[Session]',
              request: 'POST $url',
            ),
          ).build(httpMethod: 'POST', uri: Uri.parse(url), nonce: nonce);

      Future<Response<dynamic>> send(String proof) => dio.post<dynamic>(
            url,
            data: {'refreshToken': refreshToken, 'agentId': _agentId},
            options: Options(headers: {'DPoP': proof}),
          );

      debugPrint('[Session] → POST $url (refresh grant)');
      var response = await send(await signProof());

      // One remediation round, for the nonce the server may only hand out on
      // the first call to an endpoint it has not seen us at before.
      final offered = response.headers.value('DPoP-Nonce');
      if (!_isHandoffSuccess(response) && offered != null && offered.isNotEmpty) {
        debugPrint('[Session] ↻ Refresh refused with HTTP ${response.statusCode} '
            '— re-signing with the server nonce.');
        response = await send(await signProof(nonce: offered));
      }

      if (!_isHandoffSuccess(response)) {
        debugPrint('[Session] ⚠ Refresh refused with HTTP ${response.statusCode} '
            '— falling back to a full handoff.');
        return false;
      }

      if (!_adoptTokens(_asMap(response.data), jwk: jwk, source: 'refresh')) {
        return false;
      }
      debugPrint('[Session] ✔ Access token refreshed without a handoff '
          '(${_remainingLabel()}).');
      return true;
    } catch (e) {
      debugPrint('[Session] ⚠ Refresh failed ($e) — falling back to a full handoff.');
      return false;
    }
  }

  /// Takes the tokens out of a handoff or refresh response, after checking they
  /// are bound to the key sitting in this device's keystore.
  ///
  /// Returns false when that binding does not hold: tokens we could never prove
  /// possession of, so starting a session on them would produce a run of 401s
  /// with a worse explanation than refusing them here.
  ///
  /// Fields absent from a refresh response keep the value the handoff
  /// established — a refresh restates the token, not the whole session.
  static bool _adoptTokens(
    Map<String, dynamic> data, {
    required EcPublicJwk jwk,
    required String source,
  }) {
    final keyHash = _str(data, 'dpopPublicKeyHash');
    if (keyHash != null && !jwk.matchesThumbprint(keyHash)) {
      debugPrint('[Session] ❌ dpopPublicKeyHash mismatch on $source — server '
          'bound tokens to "$keyHash", local key is "${jwk.thumbprint}". '
          'Discarding them (possible interception or key substitution).');
      resetSession();
      return false;
    }

    final access = _str(data, 'accessToken');
    if (access == null) {
      debugPrint('[Session] ❌ $source response carried no accessToken.');
      return false;
    }

    _accessToken = access;
    _refreshToken = _str(data, 'refreshToken') ?? _refreshToken;
    _expiresInSec = (data['expiresIn'] as num?)?.toInt() ?? _expiresInSec;
    _tokenType = _str(data, 'tokenType') ?? _tokenType ?? 'DPoP';
    _dpopPublicKeyHash = keyHash ?? _dpopPublicKeyHash;
    _deviceId = _str(data, 'deviceId') ?? _deviceId;
    _sessionExpired = false;

    _expiresAt = _expiryFor(_expiresInSec);
    updateLastRequestTime();
    return true;
  }

  /// When a token with [lifetimeSec] of life left stops being offered, counted
  /// from now on the device clock.
  ///
  /// A duration is the same length in any frame, so this needs no agreement
  /// with the server about what time it *is* — unlike the `iat` on a proof,
  /// which does. Null when the server stated no lifetime.
  static DateTime? _expiryFor(int? lifetimeSec) {
    if (lifetimeSec == null || lifetimeSec <= 0) return null;
    return DateTime.now()
        .add(Duration(seconds: lifetimeSec) - _guardFor(lifetimeSec));
  }

  /// Installs a session without a network round trip. Tests only — it is the
  /// only way to exercise the reuse and expiry rules without standing a handoff
  /// server up. [expiresAt] overrides the expiry [expiresInSec] would imply, so
  /// a test can hold a token that has already lapsed.
  @visibleForTesting
  static void debugSetSession({
    required String accessToken,
    String? refreshToken,
    int? expiresInSec,
    DateTime? expiresAt,
    String? agentId,
    String? deviceId,
  }) {
    _accessToken = accessToken;
    _refreshToken = refreshToken;
    _expiresInSec = expiresInSec;
    _expiresAt = expiresAt ?? _expiryFor(expiresInSec);
    _agentId = agentId;
    _deviceId = deviceId;
    _tokenType = 'DPoP';
    _sessionExpired = false;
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
  /// Not called directly — [ensureSession] runs this only once reusing and
  /// refreshing have both been ruled out, and serialises overlapping runs.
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

        // 5.2  The binding is verified inside [_adoptTokens]: the server
        //      reports the thumbprint of the key it bound the tokens to, and if
        //      that is not the key in our keystore something between us
        //      substituted its own. Those tokens are refused rather than used
        //      to start a session on a credential we could never prove
        //      possession of.
        //
        //      A fresh handoff replaces the session outright, so nothing of the
        //      old one is carried over into it.
        resetSession();
        if (!_adoptTokens(data, jwk: jwk, source: 'handoff')) return false;
        _agentId = agentId.id;

        debugPrint(
          keyHash != null
              ? '[Handshake] [Phase 5] ✔ Key binding verified — tokens bound to our keystore key.'
              : '[Handshake] [Phase 5] ⚠ Response carried no dpopPublicKeyHash — binding unverified.',
        );
        debugPrint('[Handshake] [Phase 5] ✔ Received $_tokenType-bound session tokens '
            '(access+refresh, expiresIn=${_expiresInSec ?? "?"}s, ${_remainingLabel()}).');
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

  /// True when a refusal is about the *proof*, not the token.
  ///
  /// The distinction decides who handles it: a proof challenge belongs to the
  /// DPoP interceptor, which re-signs and retries on its own, and re-minting
  /// the session for one would spend a handoff on a problem a new token cannot
  /// fix.
  static bool isProofChallenge(Response<dynamic> response) =>
      _proofChallenge(response) != null;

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
    // Costs nothing on the common path: the token from the last tick is reused
    // until it actually expires.
    if (!hasLiveSession) {
      final success = await ensureSession();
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
    } else {
      debugPrint('[PayloadService] Session in hand (${_remainingLabel()}) — '
          'posting without a handoff.');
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

    // A 401 mid-loop means the token stopped being accepted — it lapsed early,
    // or the server dropped the session. Worth exactly one recovery: a refresh
    // if the deployment has an endpoint for it, a full handoff otherwise. A
    // second 401 on a freshly minted token is not a token problem, and retrying
    // it would only spend handoffs on a server that is refusing us for some
    // other reason.
    var recoveryTried = false;
    Future<bool> recoverSession(Response<dynamic>? response) async {
      if (recoveryTried) return false;
      if (response != null && isProofChallenge(response)) return false;
      recoveryTried = true;
      debugPrint('[PayloadService] ↻ 401 — re-establishing the session, then '
          'retrying this post once.');
      final ok = await ensureSession(force: true);
      // A full handoff mints a new agentId, and the body is re-encoded from
      // this map on every attempt — so the retry must carry the new identity,
      // not the one the refused post was keyed on.
      if (ok) payload['agentId'] = _agentId;
      return ok;
    }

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
          // The recovery round is not charged as a retry: `attempt--` here and
          // the loop's `attempt++` cancel out, so the post is made again with
          // the new token and the configured retry budget is left intact. It
          // can only happen once — `recoverSession` refuses a second time.
          if (await recoverSession(response)) {
            attempt--;
            continue;
          }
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
          if (await recoverSession(e.response)) {
            attempt--;
            continue;
          }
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
