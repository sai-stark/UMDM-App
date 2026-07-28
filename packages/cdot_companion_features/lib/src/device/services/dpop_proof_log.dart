import 'dart:convert';

import 'package:cdot_security/cdot_security.dart';
import 'package:flutter/foundation.dart';

import '../config/app_config.dart';

/// Builds a [DpopProofSink] that prints every signed proof claim-by-claim
/// under [tag], annotating whether `htm`/`htu` were pinned by managed config
/// and how far `iat` was shifted from the device clock.
///
/// Nothing sensitive is printed: `ath` is already a hash and the signature is
/// reduced to its length. The proof is short-lived and single-use, so the
/// compact JWS itself is only printed in debug builds.
DpopProofSink dpopProofLogger(
  AppConfig config, {
  required String tag,
  required String request,
}) {
  return ({
    required Map<String, Object> header,
    required Map<String, Object> payload,
    required String jws,
  }) {
    final iat = payload['iat']! as int;
    final offset = config.incrementIat - config.decrementIat;

    debugPrint('$tag ┌─ DPoP proof signed for $request');
    debugPrint('$tag │  header : ${jsonEncode(header)}');
    debugPrint('$tag │  jti    : ${payload['jti']}');
    debugPrint('$tag │  htm    : ${payload['htm']}'
        '${config.dpopHtm != null ? "  (pinned by config)" : "  (from request)"}');
    debugPrint('$tag │  htu    : ${payload['htu']}'
        '${config.dpopHtu != null ? "  (pinned by config)" : "  (from request)"}');
    final clock = ServerClock.instance;
    debugPrint('$tag │  iat    : $iat  '
        '(${DateTime.fromMillisecondsSinceEpoch(iat * 1000, isUtc: true).toIso8601String()})');
    debugPrint('$tag │  ↳ clock: ${clock.isSynced ? "${clock.sourceKind.name} "
        "(skew ${clock.offset.inMilliseconds}ms, from ${clock.source})"
        : "device — time never resolved from NTP or the server"}'
        '${offset == 0 ? "" : ", manual ${offset > 0 ? "+" : ""}$offset s "
            "(+${config.incrementIat} -${config.decrementIat})"}');
    debugPrint('$tag │  ↳ device now = ${DateTime.now().toUtc().toIso8601String()}');
    debugPrint('$tag │  ath    : ${payload['ath'] ?? "(absent — no access token)"}');
    debugPrint('$tag │  nonce  : ${payload['nonce'] ?? "(absent — no server nonce)"}');
    debugPrint('$tag └─ jws    : len=${jws.length}'
        '${kDebugMode ? "  $jws" : ""}');
  };
}
