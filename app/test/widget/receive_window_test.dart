import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:localsend_app/provider/network/server/receive_gate.dart';
import 'package:localsend_app/provider/network/server/server_provider.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/util/native/receive_lifecycle.dart';
import 'package:localsend_app/widget/watcher/window_watcher.dart';
import 'package:refena_flutter/refena_flutter.dart';

import '../mocks.mocks.dart';

class _WindowServer extends ServerService {
  _WindowServer(this._gate);

  final ReceiveGate _gate;

  @override
  ReceiveGate get gate => _gate;
}

void main() {
  testWidgets('Windows: blur preserves a visible Receive tab, not a minimized, hidden or locked receiver', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    final messenger = tester.binding.defaultBinaryMessenger;
    const windows = MethodChannel('window_manager');
    const session = MethodChannel('receive/windows_session');
    messenger.setMockMethodCallHandler(windows, (_) async => true);
    messenger.setMockMethodCallHandler(session, (_) async => true);

    final events = <String>[];
    final gate = ReceiveGate(
      start: (_) async => events.add('start'),
      stop: () async => events.add('stop'),
      revoke: () => events.add('revoke'),
      onError: (error, stack) => fail('$error'),
    );
    Future<void> emit(MethodChannel channel, MethodCall call) async {
      await messenger.handlePlatformMessage(channel.name, channel.codec.encodeMethodCall(call), null);
      await tester.pump();
      await gate.settled;
    }

    Future<void> window(String event) => emit(windows, MethodCall('onEvent', {'eventName': event}));

    try {
      await tester.pumpWidget(
        RefenaScope(
          overrides: [
            persistenceProvider.overrideWithValue(MockPersistenceService()),
            serverProvider.overrideWithNotifier((ref) => _WindowServer(gate)),
          ],
          child: const WindowWatcher(child: SizedBox()),
        ),
      );
      await tester.pump();
      gate.update(selected: true, ready: true, foreground: receiveForeground(AppLifecycleState.resumed));
      await gate.settled;
      final lease = gate.lease;
      gate.update(foreground: receiveForeground(AppLifecycleState.inactive));
      await window('blur');
      expect(gate.owns(lease), isTrue);
      expect(events, ['start']);
      await window('minimize');
      await window('focus');
      expect(gate.allowed, isFalse);
      await window('restore');
      expect(gate.allowed, isTrue);
      await emit(session, const MethodCall('available', false));
      await window('focus');
      expect(gate.allowed, isFalse);
      await window('hide');
      await emit(session, const MethodCall('available', true));
      expect(gate.allowed, isFalse);
      await window('show');
      expect(gate.allowed, isTrue);
      gate.update(foreground: receiveForeground(AppLifecycleState.hidden));
      expect(gate.allowed, isFalse);
      gate.update(selected: false, foreground: receiveForeground(AppLifecycleState.resumed));
      await window('restore');
      expect(gate.allowed, isFalse);
      expect(events, ['start', 'revoke', 'stop', 'start', 'revoke', 'stop', 'start', 'revoke', 'stop']);
    } finally {
      await tester.pumpWidget(const SizedBox());
      messenger.setMockMethodCallHandler(windows, null);
      messenger.setMockMethodCallHandler(session, null);
      debugDefaultTargetPlatformOverride = null;
    }
  });

  test('inactive is not a receive permission on Android or macOS', () {
    for (final platform in [TargetPlatform.android, TargetPlatform.macOS]) {
      debugDefaultTargetPlatformOverride = platform;
      try {
        expect(receiveForeground(AppLifecycleState.inactive), isFalse);
        expect(receiveForeground(AppLifecycleState.resumed), isTrue);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    }
  });
}
