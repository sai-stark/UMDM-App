import 'dart:io' show HttpDate;

import 'package:cdot_security/cdot_security.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final clock = ServerClock.instance;

  setUp(clock.reset);
  tearDown(clock.reset);

  test('is unsynced and offset-free until a Date is seen', () {
    expect(clock.isSynced, isFalse);
    expect(clock.offset, Duration.zero);
    expect(
      clock.now().difference(DateTime.now().toUtc()).abs(),
      lessThan(const Duration(seconds: 1)),
    );
  });

  test('learns a positive offset when the server runs ahead', () {
    final ahead = DateTime.now().toUtc().add(const Duration(minutes: 7));
    expect(clock.learnFrom(HttpDate.format(ahead), source: 'probe'), isTrue);

    expect(clock.isSynced, isTrue);
    expect(clock.source, 'probe');
    // HTTP dates are second-granular, so allow the truncation.
    expect(
      (clock.offset - const Duration(minutes: 7)).abs(),
      lessThan(const Duration(seconds: 2)),
    );
    expect(
      clock.now().difference(ahead).abs(),
      lessThan(const Duration(seconds: 2)),
    );
  });

  test('learns a negative offset when the device runs ahead', () {
    final behind = DateTime.now().toUtc().subtract(const Duration(minutes: 3));
    clock.learnFrom(HttpDate.format(behind));
    expect(clock.offset.isNegative, isTrue);
    expect(
      (clock.offset + const Duration(minutes: 3)).abs(),
      lessThan(const Duration(seconds: 2)),
    );
  });

  test('ignores absent, empty and unparseable Date headers', () {
    expect(clock.learnFrom(null), isFalse);
    expect(clock.learnFrom(''), isFalse);
    expect(clock.learnFrom('not a date'), isFalse);
    expect(clock.isSynced, isFalse);
  });

  test('reset forgets the sample', () {
    clock.learnFrom(HttpDate.format(DateTime.now().toUtc()));
    expect(clock.isSynced, isTrue);
    clock.reset();
    expect(clock.isSynced, isFalse);
    expect(clock.offset, Duration.zero);
  });
}
