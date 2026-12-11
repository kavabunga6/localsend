import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:localsend_app/provider/network/server/receive_gate.dart';

/// On Windows inactive also means that another window has keyboard focus.
/// All other platforms keep the stricter foreground-only behavior.
bool receiveForeground(AppLifecycleState? state) =>
    state == AppLifecycleState.resumed || (defaultTargetPlatform == TargetPlatform.windows && state == AppLifecycleState.inactive);

/// Tracks independent causes of unavailability. Focus cannot override a
/// minimize, hide or lock event. If native notifications are unavailable,
/// fall back to requiring focus instead of accepting in the background.
class WindowsReceiveWindow {
  static const _channel = MethodChannel('receive/windows_session');
  final ReceiveGate gate;
  bool _hidden;
  bool _minimized = false;
  bool _focused;
  bool? _session;
  bool _disposed = false;

  WindowsReceiveWindow(this.gate, {required bool hidden, required bool focused}) : _hidden = hidden, _focused = focused;

  Future<void> start() async {
    _publish();
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'available' && !_disposed) {
        _session = call.arguments == true;
        _publish();
      }
    });
    try {
      final current = await _channel.invokeMethod<bool>('available');
      if (!_disposed && _session == null) {
        _session = current;
        _publish();
      }
    } on PlatformException {
      // Keep requiring focus.
    } on MissingPluginException {
      // Older runner or WTS registration failed.
    }
  }

  void onEvent(String event) {
    switch (event) {
      case 'close':
      case 'hide':
        _hidden = true;
      case 'show':
        _hidden = false;
      case 'minimize':
        _minimized = true;
      case 'restore':
      case 'maximize':
        _minimized = false;
      case 'blur':
        _focused = false;
      case 'focus':
        _focused = true;
      default:
        return;
    }
    _publish();
  }

  void _publish() {
    gate.update(windowActive: !_hidden && !_minimized, sessionAvailable: _session ?? _focused);
  }

  void dispose() {
    _disposed = true;
    _channel.setMethodCallHandler(null);
    gate.update(sessionAvailable: false);
  }
}
