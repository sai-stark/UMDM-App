// Manual runner: resolve the time from the REAL production chain — the NTP
// server managed config points at, then the backend's time endpoint — and
// print exactly what a device would print. Nothing is mocked.
//
//   flutter test test/live_time_sync_check_test.dart --run-skipped
//
// It needs outbound UDP/123 and reachability to cmdm.cdot.in, so `dart_test.yaml`
// skips the `live` tag by default — a backend change must not fail the build.
@Tags(['live'])
library;

import 'package:cdot_security/cdot_security.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

const _ntpServer = 'ntp.cdotb.ernet.in';
const _timeApiUrl = 'https://cmdm.cdot.in/uemb/api/admin/keycloak/time';

void _log(String message) => debugPrint('[Clock] $message');

void main() {
  setUp(ServerClock.instance.reset);

  test('resolves the true time from the production chain', () async {
    final result = await TimeSyncService.instance.sync(
      ntpServers: const [_ntpServer],
      timeApiUrl: _timeApiUrl,
      onLog: _log,
    );

    expect(result.isSynced, isTrue,
        reason: 'neither $_ntpServer nor $_timeApiUrl answered',);
    expect(result.source, ClockSource.ntp,
        reason: 'NTP is the primary source; it answering is the happy path',);
  });

  test('falls through to the time endpoint when NTP is unreachable', () async {
    final result = await TimeSyncService.instance.sync(
      // Reserved by RFC 2606 — guaranteed not to resolve.
      ntpServers: const ['ntp.invalid'],
      timeApiUrl: _timeApiUrl,
      ntpTimeout: const Duration(seconds: 2),
      onLog: _log,
    );

    expect(result.source, ClockSource.timeApi);
  });
}
