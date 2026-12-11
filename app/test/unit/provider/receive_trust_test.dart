import 'dart:async';

import 'package:localsend_app/provider/network/server/receive_trust.dart';
import 'package:test/test.dart';

void main() {
  final peer = 'ab' * 32;
  final other = 'cd' * 32;
  late String key;
  late Map<String, List<String>> cache;
  late ReceiveTrust trust;
  late Future<bool> Function() persist;

  setUp(() {
    key = 'first';
    cache = {};
    persist = () async => true;
    trust = ReceiveTrust(
      currentKey: () => key,
      read: (key) => cache[key],
      write: (key, values) {
        cache[key] = values; // optimistic cache, as in SharedPreferences
        return persist();
      },
      remove: (key) async {
        cache.remove(key);
        return true;
      },
    );
  });

  test('failed platform writes cannot grant auto-receive, even after another successful write', () async {
    persist = () async => false;
    expect(await trust.verify(peer), isFalse);
    expect(cache[key], [peer]);
    expect(trust.peers, isEmpty);
    persist = () async => throw StateError('storage unavailable');
    expect(await trust.verify(peer), isFalse);
    persist = () async => true;
    expect(await trust.verify(other), isTrue);
    expect(trust.peers, [other]);
    expect(cache[key], [other]);
    key = 'replacement';
    expect(trust.peers, isEmpty);
  });

  test('revocation beats a pending grant and invalid fingerprints never persist', () async {
    expect(await trust.verify('alias'), isFalse);
    expect(cache, isEmpty);
    final started = Completer<void>();
    final saved = Completer<bool>();
    persist = () {
      started.complete();
      return saved.future;
    };
    final grant = trust.verify(peer);
    await started.future;
    expect(trust.peers, isEmpty);
    final cleared = trust.clear();
    saved.complete(true);
    expect(await grant, isFalse);
    expect(await cleared, isTrue);
    expect(trust.peers, isEmpty);
    expect(cache, isEmpty);
  });
}
