/// A lease represents one uninterrupted visit to Receive in a visible app.
/// Leaving the tab or hiding the window invalidates it *synchronously*, even
/// while the native listener is still starting or waiting for the OS to stop.
class ReceiveGate {
  final Future<void> Function(int lease) start;
  final Future<void> Function() stop;
  final void Function() revoke;
  final void Function(Object error, StackTrace stack) onError;

  ReceiveGate({required this.start, required this.stop, required this.revoke, required this.onError});

  bool _ready = false;
  bool _selected = false;
  bool _foreground = false;
  bool _windowActive = true;
  bool _sessionAvailable = true;
  bool _history = false;
  int _lease = 0;
  Future<void> _tail = Future.value();

  bool get allowed => _ready && _selected && _foreground && _windowActive && _sessionAvailable && !_history;
  int get lease => _lease;
  bool owns(int lease) => allowed && _lease == lease;
  Future<void> get settled => _tail;

  void update({bool? ready, bool? selected, bool? foreground, bool? windowActive, bool? sessionAvailable, bool? history, bool retry = false}) {
    final wasAllowed = allowed;
    _ready = ready ?? _ready;
    _selected = selected ?? _selected;
    _foreground = foreground ?? _foreground;
    _windowActive = windowActive ?? _windowActive;
    _sessionAvailable = sessionAvailable ?? _sessionAvailable;
    _history = history ?? _history;
    if (wasAllowed == allowed && !(allowed && retry)) {
      return;
    }
    final lease = ++_lease;
    if (wasAllowed) {
      revoke();
      _tail = _tail.then<void>((_) => stop()).catchError(onError);
    }
    if (allowed) {
      _tail = _tail
          .then<void>((_) async {
            if (owns(lease)) {
              await start(lease);
            }
          })
          .catchError(onError);
    }
  }
}

/// Only a client certificate proven by this HTTPS connection is eligible.
/// Favorites, JSON claims, device aliases and legacy quick-save settings
/// are deliberately not inputs to this decision.
bool mayAutoReceive({required bool https, required bool isMessage, required String? peer, required Iterable<String> verified}) {
  return https && !isMessage && peer != null && isCertificateHash(peer) && verified.contains(peer);
}

bool isCertificateHash(String hash) => hash.length == 64 && RegExp(r'^[A-Fa-f0-9]+$').hasMatch(hash);
