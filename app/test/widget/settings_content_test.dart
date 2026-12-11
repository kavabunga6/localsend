import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/persistence/color_mode.dart';
import 'package:localsend_app/pages/tabs/settings_tab.dart';
import 'package:localsend_app/pages/tabs/settings_tab_vm.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/provider/settings_provider.dart';
import 'package:localsend_app/provider/tv_provider.dart';
import 'package:localsend_app/widget/settings_surface.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:localsend_isolates/model/device_info_result.dart';
import 'package:mockito/mockito.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:refena_flutter/refena_flutter.dart';

import '../mocks.mocks.dart';

class _Store extends MockPersistenceService {
  @override
  List<String> get verifiedSenders => const [];
  @override
  bool getAlwaysOnTop() => false;
}

Future<_Store> _mount(
  WidgetTester tester, {
  required double width,
  double scale = 1,
  bool dark = false,
  String? savedFolder,
  Future<String?> Function()? chooseFolder,
}) async {
  tester.view.physicalSize = Size(width, 630);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final previousLocale = LocaleSettings.currentLocale;
  await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ru));
  addTearDown(() => LocaleSettings.setLocaleSync(previousLocale));

  final store = _Store();
  const alias = 'Устройство с очень длинным системным именем для проверки размеров';
  when(store.getAlias()).thenReturn(alias);
  when(store.getDestination()).thenReturn(savedFolder);
  when(store.getColorMode()).thenReturn(ColorMode.localsend);
  final controllers = List.generate(5, (_) => TextEditingController());
  controllers.first.text = alias;
  addTearDown(() {
    for (final controller in controllers) {
      controller.dispose();
    }
  });
  PackageInfo.setMockInitialValues(
    appName: 'LocalSend Receive',
    packageName: 'org.localsend.localsend_app.receive',
    version: '1.19.3',
    buildNumber: '68',
    buildSignature: '',
    installerStore: null,
  );

  await tester.pumpWidget(
    RefenaScope(
      overrides: [
        persistenceProvider.overrideWithValue(store),
        tvProvider.overrideWithValue(false),
        settingsProvider.overrideWithNotifier((_) => SettingsService(store)),
      ],
      child: MaterialApp(
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: dark ? ThemeData.dark() : ThemeData.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(
          body: Consumer(
            builder: (context, ref) {
              final settings = ref.watch(settingsProvider);
              return SettingsContent(
                chooseFolder: chooseFolder ?? () async => null,
                vm: SettingsTabVm(
                  advanced: settings.advancedSettings,
                  aliasController: controllers[0],
                  deviceModelController: controllers[1],
                  portController: controllers[2],
                  timeoutController: controllers[3],
                  multicastController: controllers[4],
                  settings: settings,
                  serverState: null,
                  deviceInfo: DeviceInfoResult(deviceType: DeviceType.desktop, deviceModel: null, androidSdkInt: null),
                  colorModes: [ColorMode.localsend],
                  autoStart: false,
                  autoStartLaunchHidden: false,
                  showInContextMenu: false,
                  softwareRendering: false,
                  onChangeTheme: (_, _) {},
                  onChangeColorMode: (_, _) {},
                  onTapLanguage: (_) {},
                  onToggleAutoStart: (_) {},
                  onToggleAutoStartLaunchHidden: (_) {},
                  onToggleShowInContextMenu: (_) {},
                  onToggleSoftwareRendering: (_) {},
                  onTapRestartServer: (_) {},
                  onTapStartServer: (_) {},
                  onTapStopServer: () {},
                  onTapAdvanced: (_) {},
                ),
              );
            },
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return store;
}

void main() {
  testWidgets('device and receive settings fit a Russian 320px layout at 200% text', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    try {
      await _mount(tester, width: 320, scale: 2);
      expect(find.text('Это устройство'), findsOneWidget);
      expect(find.text(t.settingsTab.receive.destination), findsOneWidget);
      expect(find.text(t.settingsTab.network.port), findsNothing);
      final advanced = find.text(t.settingsTab.advancedSettings);
      await tester.ensureVisible(advanced);
      await tester.pumpAndSettle();
      await tester.tap(advanced);
      await tester.pumpAndSettle();
      expect(find.text(t.settingsTab.network.port), findsOneWidget);
      await tester.ensureVisible(find.text(t.settingsTab.network.port));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('cancel keeps a custom save folder; a separate action resets it', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      const folder = '/transfer/Длинное имя папки/Принятые файлы';
      final store = await _mount(tester, width: 1024, dark: true, savedFolder: folder);
      final row = find.widgetWithText(SettingsLink, t.settingsTab.receive.destination);
      expect(find.text(folder), findsOneWidget);
      await tester.tap(row);
      await tester.pumpAndSettle();
      verifyNever(store.setDestination(null));
      expect(find.text(folder), findsOneWidget);
      await tester.tap(find.text('Вернуть стандартную папку'));
      await tester.pumpAndSettle();
      verify(store.setDestination(null)).called(1);
      expect(find.text(t.settingsTab.receive.downloads), findsOneWidget);
      expect(tester.takeException(), isNull);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
