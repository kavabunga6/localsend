import 'dart:async';
import 'dart:io';

// Runs with a standalone Dart SDK before Flutter packages are available.
// ignore: always_use_package_imports
// Standalone smoke test, deliberately usable without Flutter package resolution.
// ignore: avoid_relative_lib_imports
import '../lib/provider/network/server/receive_gate.dart';

void verify(bool ok, String label) {
  if (!ok) throw StateError(label);
  stdout.writeln('PASS: $label');
}

Future<void> main() async {
  final entries = <String>[];
  final binding = Completer<void>();
  final bindingStarted = Completer<void>();
  late ReceiveGate gate;
  gate = ReceiveGate(
    start: (lease) async {
      if (!bindingStarted.isCompleted) bindingStarted.complete();
      await binding.future;
      entries.add(gate.owns(lease) ? 'start' : 'stale');
    },
    stop: () async => entries.add('stop'),
    revoke: () => entries.add('revoke'),
    onError: (e, stack) => throw e,
  );
  gate.update(ready: true, foreground: true);
  await gate.settled;
  verify(entries.isEmpty, 'No receiver on launch');
  gate.update(selected: true);
  await bindingStarted.future;
  gate.update(selected: false);
  gate.update(selected: true);
  binding.complete();
  await gate.settled;
  verify(entries.join('/') == 'revoke/stale/stop/start', 'Reopen during native bind');
  for (final leave in <void Function()>[
    () => gate.update(windowActive: false),
    () => gate.update(foreground: false),
    () => gate.update(history: true),
    () => gate.update(selected: false),
  ]) {
    final old = gate.lease;
    leave();
    if (gate.owns(old)) throw StateError('Stale lease');
    await gate.settled;
    if (entries.last != 'stop') throw StateError('Missing stop');
    gate.update(windowActive: true, foreground: true, history: false, selected: true);
    await gate.settled;
    if (entries.last != 'start') throw StateError('Missing start');
  }
  verify(entries.length == 16, 'Window blur, background, history and tab switch');
  final pin = 'FA' * 32;
  bool auto(String? p, {bool tls = true, bool msg = false}) => mayAutoReceive(https: tls, isMessage: msg, peer: p, verified: [pin]);
  verify(
    auto(pin) && !auto('fake') && !auto(null) && !auto('AB' * 32) && !auto(pin, tls: false) && !auto(pin, msg: true),
    'TLS-only pinned receipt; no plain HTTP, messages, empty or unknown identities',
  );

  // Exercise an actual loopback listener without binding a network interface.
  // This checks the gate, not the Flutter/FRB transport.
  ServerSocket? listener;
  final local = InternetAddress.loopbackIPv4;
  final socketGate = ReceiveGate(
    start: (lease) async {
      listener = await ServerSocket.bind(local, 0);
      listener!.listen((socket) => socket.destroy());
    },
    stop: () async {
      await listener?.close();
      listener = null;
    },
    revoke: () {},
    onError: (e, stack) => throw e,
  );
  socketGate.update(ready: true, foreground: true, selected: true);
  await socketGate.settled;
  final port = listener!.port;
  final socket = await Socket.connect(local, port, timeout: const Duration(seconds: 1));
  socket.destroy();
  socketGate.update(selected: false);
  await socketGate.settled;
  bool refused = false;
  try {
    final lateSocket = await Socket.connect(local, port, timeout: const Duration(seconds: 1));
    lateSocket.destroy();
  } on SocketException {
    refused = true;
  }
  verify(refused, 'Loopback accepts during Receive and refuses after closing');
}
