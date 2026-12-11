import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:localsend_app/provider/device_info_provider.dart';
import 'package:localsend_app/provider/network/server/server_provider.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/provider/settings_provider.dart';
import 'package:localsend_isolates/isolate.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:localsend_isolates/model/device_info_result.dart';
import 'package:localsend_isolates/model/dto/multicast_dto.dart';
import 'package:localsend_isolates/model/stored_security_context.dart';
import 'package:refena_flutter/refena_flutter.dart';

import '../../mocks.mocks.dart';

class _ReceivePreferences extends MockPersistenceService {
  String _alias = 'Receive test';

  @override
  String getAlias() => _alias;

  @override
  Future<void> setAlias(String? alias) async {
    _alias = alias ?? 'Receive test';
  }

  @override
  int getPort() => 53317;

  @override
  bool getAlwaysOnTop() => false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('release without observers: advertise only after bind, revoke before stopping', () async {
    final prefs = _ReceivePreferences();
    final initial = SyncState(
      rootIsolateToken: Object(),
      securityContext: const StoredSecurityContext(privateKey: '', publicKey: '', certificate: '', certificateHash: ''),
      deviceInfo: DeviceInfoResult(deviceType: DeviceType.desktop, deviceModel: null, androidSdkInt: null),
      alias: 'Receive test',
      port: 53317,
      networkWhitelist: null,
      networkBlacklist: null,
      protocol: ProtocolType.https,
      multicastGroup: '224.0.0.167',
      discoveryTimeout: 500,
      serverRunning: false,
      download: false,
    );
    final events = StreamController<HttpServerEvent>();
    final waitingForBind = Completer<void>();
    final canStop = Completer<void>();
    var stopped = false;
    final ref = RefenaContainer(
      // Matches the release app. A debug observer would mask the regression in Refena 3.5.0.
      observers: const [],
      overrides: [
        deviceRawInfoProvider.overrideWithValue(initial.deviceInfo),
        persistenceProvider.overrideWithValue(prefs),
        parentIsolateProvider.overrideWithReducer(
          notifier: (_) => IsolateController(initialState: ParentIsolateState.initial(initial)),
          reducer: {
            IsolateHttpServerStartAction: (state) {
              waitingForBind.complete();
              return (state, events.stream);
            },
            IsolateHttpServerStopAction: (state) async {
              await canStop.future;
              stopped = true;
              return state;
            },
          },
        ),
      ],
    );
    final gate = ref.notifier(serverProvider).gate;
    bool advertised() => ref.read(parentIsolateProvider).syncState.serverRunning;
    gate.update(ready: true, foreground: true, selected: true);
    await waitingForBind.future.timeout(const Duration(seconds: 5));
    expect(advertised(), isFalse);
    events.add(HttpServerStartedEvent());
    await gate.settled;
    expect(ref.read(serverProvider), isNotNull);
    expect(advertised(), isTrue);
    gate.update(selected: false);
    expect(advertised(), isFalse);
    expect(stopped, isFalse);
    canStop.complete();
    await gate.settled;
    expect(stopped, isTrue);
    expect(ref.read(serverProvider), isNull);
    expect(advertised(), isFalse);
    await events.close();

    final settings = ref.notifier(settingsProvider);
    await settings.setAlias('Updated');
    await settings.setPort(55317);
    await settings.setPort(90000);
    await settings.setNetworkWhitelist(['Home']);
    await settings.setNetworkBlacklist(['Other']);
    await settings.setDiscoveryTimeout(1200);
    await settings.setMulticastGroup('224.0.0.222');
    await settings.setDeviceModel('Laptop');
    final sync = ref.read(parentIsolateProvider).syncState;
    expect(sync.alias, 'Updated');
    expect(sync.port, 55317);
    expect(sync.networkWhitelist, ['Home']);
    expect(sync.networkBlacklist, ['Other']);
    expect(sync.discoveryTimeout, 1200);
    expect(sync.multicastGroup, '224.0.0.222');
    expect(sync.deviceInfo.deviceModel, 'Laptop');
    expect(sync.serverRunning, isFalse);
    await settings.setNetworkWhitelist(null);
    expect(ref.read(parentIsolateProvider).syncState.networkWhitelist, isNull);
  });
}
