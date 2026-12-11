import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:localsend_app/config/theme.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/cross_file.dart';
import 'package:localsend_app/model/persistence/color_mode.dart';
import 'package:localsend_app/model/send_mode.dart';
import 'package:localsend_app/pages/selected_files_page.dart';
import 'package:localsend_app/pages/tabs/send_tab.dart';
import 'package:localsend_app/pages/tabs/send_tab_vm.dart';
import 'package:localsend_app/provider/animation_provider.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/provider/selection/selected_sending_files_provider.dart';
import 'package:localsend_app/provider/tv_provider.dart';
import 'package:localsend_app/widget/dialogs/add_file_dialog.dart';
import 'package:localsend_app/widget/file_selection_card.dart';
import 'package:localsend_app/widget/file_thumbnail.dart';
import 'package:localsend_app/widget/nearby_transfer_surface.dart';
import 'package:localsend_isolates/isolate.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:localsend_isolates/model/file_type.dart';
import 'package:refena_flutter/refena_flutter.dart';

import '../mocks.mocks.dart';

class _SyncState extends Fake implements SyncState {}

class _Selection extends SelectedSendingFilesNotifier {
  final int count;
  _Selection(this.count);

  @override
  List<CrossFile> init() => List.generate(
    count,
    (i) => CrossFile(
      name: 'Проект/Годовой отчёт ${'декабрь ' * 14}$i.pdf',
      fileType: FileType.pdf,
      size: 1250000,
      thumbnail: null,
      asset: null,
      path: null,
      bytes: null,
      lastModified: null,
      lastAccessed: null,
    ),
  );
}

Future<void> _pumpSend(
  WidgetTester tester, {
  required int count,
  double width = 320,
  double scale = 1,
  List<Device> neighbors = const [],
  ValueChanged<Device>? onOpen,
}) async {
  tester.view.physicalSize = Size(width, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final previousLocale = LocaleSettings.currentLocale;
  await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ru));
  addTearDown(() => LocaleSettings.setLocaleSync(previousLocale));

  await tester.pumpWidget(
    RefenaScope(
      overrides: [
        persistenceProvider.overrideWithValue(MockPersistenceService()),
        tvProvider.overrideWithValue(false),
        parentIsolateProvider.overrideWithNotifier((_) => IsolateController(initialState: ParentIsolateState.initial(_SyncState()))),
        animationProvider.overrideWithBuilder((_) => false),
        selectedSendingFilesProvider.overrideWithNotifier((_) => _Selection(count)),
        sendTabVmProvider.overrideWithBuilder(
          (ref) => SendTabVm(
            sendMode: SendMode.single,
            selectedFiles: ref.watch(selectedSendingFilesProvider),
            localIps: const [],
            nearbyDevices: neighbors,
            favoriteDevices: const [],
            onTapAddress: (_) async {},
            onTapFavorite: (_) async {},
            onTapSendMode: (_, _) async {},
            onTapDevice: (_, device) async => onOpen?.call(device),
            onTapDeviceMultiSend: (_, _) async {},
          ),
        ),
      ],
      child: MaterialApp(
        theme: getTheme(ColorMode.localsend, Colors.teal, Brightness.light, null, isTv: false),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: const Scaffold(body: SendTab()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  const neighbor = Device(
    signalingId: null,
    ip: '192.0.2.19',
    version: '2.2',
    port: 53317,
    https: true,
    fingerprint: 'test-recipient',
    alias: 'Планшет для разработчиков',
    deviceModel: 'Tablet',
    deviceType: DeviceType.mobile,
    download: false,
    channels: [],
  );

  testWidgets('a nearby tile chooses the matching recipient at narrow width and large text', (tester) async {
    Device? opened;
    await _pumpSend(tester, count: 1, scale: 2, neighbors: [neighbor], onOpen: (device) => opened = device);
    final tile = find.byType(NearbyDeviceCard);
    expect(tile, findsOneWidget);
    await tester.ensureVisible(tile);
    await tester.pumpAndSettle();
    await tester.tap(find.text(neighbor.alias));
    expect(opened, same(neighbor));
    expect(tester.takeException(), isNull);
  });

  testWidgets('device info is a distinct action from sending on dark surfaces', (tester) async {
    var sends = 0;
    var infos = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 155,
              child: NearbyDeviceCard(
                device: neighbor,
                favorite: true,
                onOpen: () => sends++,
                onDetails: () => infos++,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byIcon(Icons.info_outline));
    await tester.tap(find.text(neighbor.alias));
    expect(infos, 1);
    expect(sends, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Send shows a compact file with a readable type, size and full-name tooltip',
    (tester) async {
      await _pumpSend(tester, count: 1, width: defaultTargetPlatform == TargetPlatform.android ? 320 : 1024);
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(FileSelectionCard)).height, lessThanOrEqualTo(90));
      final title = tester.widget<Text>(find.textContaining('Годовой отчёт'));
      expect(title.overflow, TextOverflow.ellipsis);
      expect(find.byTooltip(title.data!), findsOneWidget);
      expect(find.text('PDF · 1.3 MB'), findsOneWidget);
      expect(find.byTooltip(t.selectedFilesPage.deleteAll), findsOneWidget);
      await tester.tap(find.byTooltip(t.general.add));
      await tester.pumpAndSettle();
      expect(find.byType(AddFileDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant({TargetPlatform.android, TargetPlatform.windows, TargetPlatform.macOS}),
  );

  testWidgets('Review opens the actual selection and removing a file updates Send', (tester) async {
    await _pumpSend(tester, count: 2, scale: 2);
    expect(tester.takeException(), isNull);
    expect(find.text(t.sendTab.selection.files(files: 2)), findsOneWidget);
    expect(find.text('2.5 MB'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.chevron_right));
    await tester.pumpAndSettle();
    expect(find.byType(SelectedFilesPage), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byIcon(Icons.delete).first);
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.textContaining('1.pdf'), findsOneWidget);
    await tester.tap(find.byTooltip(t.general.add));
    await tester.pumpAndSettle();
    expect(find.byType(AddFileDialog), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Large selections stay compact without building a thumbnail list', (tester) async {
    await _pumpSend(tester, count: 1000);
    expect(tester.takeException(), isNull);
    expect(find.byType(SmartFileThumbnail), findsNothing);
    expect(find.text(t.sendTab.selection.files(files: 1000)), findsOneWidget);
    expect(find.text('1.3 GB'), findsOneWidget);
    expect(tester.getSize(find.byType(FileSelectionCard)).height, lessThanOrEqualTo(90));
  });
}
