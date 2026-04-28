import 'package:cdot_security/cdot_security.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DpopNonceCache', () {
    test('stores and retrieves per-origin nonces', () {
      final cache = DpopNonceCache()
        ..write(Uri.parse('https://api.example.com/foo'), 'n1');
      expect(cache.read(Uri.parse('https://api.example.com/bar?q=1')), 'n1');
    });

    test('does not share nonces across distinct origins', () {
      final cache = DpopNonceCache()
        ..write(Uri.parse('https://api.example.com/foo'), 'n1')
        ..write(Uri.parse('https://other.example.com/foo'), 'n2');
      expect(cache.read(Uri.parse('https://api.example.com/x')), 'n1');
      expect(cache.read(Uri.parse('https://other.example.com/x')), 'n2');
    });

    test('treats default and explicit-default ports as the same origin', () {
      final cache = DpopNonceCache()
        ..write(Uri.parse('https://api.example.com/foo'), 'n1');
      expect(cache.read(Uri.parse('https://api.example.com:443/foo')), 'n1');
    });

    test('treats non-default port as a distinct origin', () {
      final cache = DpopNonceCache()
        ..write(Uri.parse('https://api.example.com:8443/foo'), 'n1');
      expect(cache.read(Uri.parse('https://api.example.com/foo')), isNull);
    });

    test('normalizes host casing', () {
      final cache = DpopNonceCache()
        ..write(Uri.parse('https://API.Example.COM/foo'), 'n1');
      expect(cache.read(Uri.parse('https://api.example.com/foo')), 'n1');
    });

    test('clear empties the cache', () {
      final cache = DpopNonceCache()
        ..write(Uri.parse('https://a.com/'), 'n1')
        ..clear();
      expect(cache.read(Uri.parse('https://a.com/')), isNull);
    });

    test('overwrites existing nonce for the same origin', () {
      final cache = DpopNonceCache()
        ..write(Uri.parse('https://a.com/'), 'old')
        ..write(Uri.parse('https://a.com/different/path'), 'new');
      expect(cache.read(Uri.parse('https://a.com/')), 'new');
    });
  });
}
