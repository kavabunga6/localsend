import 'package:localsend_app/provider/network/server/receive_gate.dart';

/// SharedPreferences mutates its cache before the platform confirms a write.
/// Authorize only the last committed snapshot, never that optimistic cache.
class ReceiveTrust {
  final String Function() currentKey;
  final List<String>? Function(String key) read;
  final Future<bool> Function(String key, List<String> peers) write;
  final Future<bool> Function(String key) remove;
  final _committed = <String, List<String>>{};
  Future<void> _tail = Future.value();
  int _revision = 0;

  ReceiveTrust({required this.currentKey, required this.read, required this.write, required this.remove});

  List<String> get peers => _snapshot(currentKey());

  List<String> _snapshot(String key) => _committed.putIfAbsent(
    key,
    () => List.unmodifiable((read(key) ?? const <String>[]).where(isCertificateHash).toSet()),
  );

  Future<bool> verify(String peer) {
    if (!isCertificateHash(peer)) return Future.value(false);
    final key = currentKey();
    final revision = _revision;
    return _enqueue(() async {
      if (revision != _revision || key != currentKey()) return false;
      final peers = List<String>.unmodifiable({..._snapshot(key), peer});
      if (!await write(key, peers) || revision != _revision || key != currentKey()) return false;
      _committed[key] = peers;
      return true;
    });
  }

  Future<bool> clear() {
    final key = currentKey();
    // Reject immediately, even while a platform write is in flight.
    _revision++;
    _committed[key] = const [];
    return _enqueue(() => remove(key));
  }

  Future<bool> _enqueue(Future<bool> Function() task) {
    final result = _tail.then((_) => task()).catchError((Object _) => false);
    _tail = result.then<void>((_) {});
    return result;
  }
}
