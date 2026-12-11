import 'dart:async';

import 'package:localsend_app/provider/network/server/receive_gate.dart';
import 'package:test/test.dart';

void main() {
  late List<String> events;
  late ReceiveGate gate;

  setUp(() {
    events = [];
    gate = ReceiveGate(
      start: (lease) async => events.add('start'),
      stop: () async => events.add('stop'),
      revoke: () => events.add('revoke'),
      onError: (error, stack) => fail('$error'),
    );
  });

  test('Cold launch, resume and hidden start never enable Receive on Send or Settings', () async {
    gate.update(ready: true, foreground: true);
    gate.update(foreground: false);
    gate.update(foreground: true, windowActive: false);
    gate.update(selected: true);
    gate.update(selected: false);
    gate.update(windowActive: true);
    gate.update(retry: true);
    await gate.settled;
    expect(events, isEmpty);
  });

  test('Tab switch revokes immediately, repeated signals do not double-bind', () async {
    gate.update(selected: true, ready: true, foreground: true);
    gate.update(selected: true);
    await gate.settled;
    final lease = gate.lease;
    expect(gate.owns(lease), isTrue);
    gate.update(selected: false);
    expect(gate.owns(lease), isFalse);
    expect(events, ['start', 'revoke']);
    await gate.settled;
    expect(events.last, 'stop');
  });

  test('OS background, minimization, loss of focus and history each close the gate', () async {
    gate.update(selected: true, ready: true, foreground: true);
    await gate.settled;
    gate.update(foreground: false);
    await gate.settled;
    gate.update(foreground: true);
    await gate.settled;
    gate.update(windowActive: false);
    gate.update(foreground: true);
    await gate.settled;
    expect(gate.allowed, isFalse);
    gate.update(windowActive: true);
    await gate.settled;
    gate.update(history: true);
    await gate.settled;
    gate.update(selected: false);
    gate.update(history: false);
    await gate.settled;
    expect(events, ['start', 'revoke', 'stop', 'start', 'revoke', 'stop', 'start', 'revoke', 'stop']);
  });

  test('A delayed bind is stale after leaving and returning; stop precedes the second start', () async {
    final bind = Completer<void>();
    final entered = Completer<void>();
    gate = ReceiveGate(
      start: (lease) async {
        if (!entered.isCompleted) entered.complete();
        await bind.future;
        events.add(gate.owns(lease) ? 'publish' : 'stale');
      },
      stop: () async => events.add('stop'),
      revoke: () => events.add('revoke'),
      onError: (error, stack) => fail('$error'),
    );
    gate.update(selected: true, ready: true, foreground: true);
    await entered.future;
    gate.update(selected: false);
    gate.update(selected: true);
    bind.complete();
    await gate.settled;
    expect(events, ['revoke', 'stale', 'stop', 'publish']);
  });

  test('Only a matching verified TLS client can auto-save files', () {
    final trusted = 'AB' * 32;
    final unknown = 'CD' * 32;
    bool auto(String? peer, {bool tls = true, bool message = false, List<String>? pins}) =>
        mayAutoReceive(https: tls, isMessage: message, peer: peer, verified: pins ?? [trusted]);
    expect(auto(trusted), isTrue);
    expect(auto(trusted, tls: false), isFalse);
    expect(auto(trusted, message: true), isFalse);
    expect(auto(trusted, pins: []), isFalse);
    expect(auto(unknown), isFalse);
    expect(auto(null), isFalse);
    expect(auto('laptop', pins: ['laptop']), isFalse);
    expect(auto('', pins: ['']), isFalse);
  });
}
