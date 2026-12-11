import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:localsend_app/config/init.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/pages/home_page_controller.dart';
import 'package:localsend_app/pages/tabs/receive_tab.dart';
import 'package:localsend_app/pages/tabs/send_tab.dart';
import 'package:localsend_app/pages/tabs/settings_tab.dart';
import 'package:localsend_app/provider/selection/selected_sending_files_provider.dart';
import 'package:localsend_app/util/native/cross_file_converters.dart';
import 'package:localsend_app/widget/nearby_transfer_surface.dart';
import 'package:localsend_app/widget/responsive_builder.dart';
import 'package:refena_flutter/refena_flutter.dart';

enum HomeTab {
  receive(Icons.sensors_rounded),
  send(Icons.arrow_upward_rounded),
  settings(Icons.settings_outlined)
  ;

  const HomeTab(this.icon);

  final IconData icon;

  String get label {
    switch (this) {
      case HomeTab.receive:
        return t.receiveTab.title;
      case HomeTab.send:
        return t.sendTab.title;
      case HomeTab.settings:
        return t.settingsTab.title;
    }
  }
}

class HomePage extends StatefulWidget {
  final HomeTab initialTab;

  /// It is important for the initializing step
  /// because the first init clears the cache
  final bool appStart;

  const HomePage({
    required this.initialTab,
    required this.appStart,
    super.key,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with Refena {
  bool _dragAndDropIndicator = false;

  @override
  void initState() {
    super.initState();

    ensureRef((ref) async {
      ref.redux(homePageControllerProvider).dispatch(ChangeTabAction(widget.initialTab));
      await postInit(context, ref, widget.appStart);
    });
  }

  @override
  Widget build(BuildContext context) {
    Translations.of(context); // rebuild on locale change
    final vm = context.watch(homePageControllerProvider);

    return DropTarget(
      onDragEntered: (_) {
        setState(() {
          _dragAndDropIndicator = true;
        });
      },
      onDragExited: (_) {
        setState(() {
          _dragAndDropIndicator = false;
        });
      },
      onDragDone: (event) async {
        // the drop may contain a mix of files and directories
        final droppedDirectories = event.files.where((file) => Directory(file.path).existsSync()).toList();
        final droppedFiles = event.files.where((file) => !Directory(file.path).existsSync()).toList();

        for (final directory in droppedDirectories) {
          await ref.redux(selectedSendingFilesProvider).dispatchAsync(AddDirectoryAction(directory.path));
        }

        if (droppedFiles.isNotEmpty) {
          await ref
              .redux(selectedSendingFilesProvider)
              .dispatchAsync(
                AddFilesAction(
                  files: droppedFiles,
                  converter: CrossFileConverters.convertXFile,
                ),
              );
        }
        if (!mounted) return;
        setState(() => _dragAndDropIndicator = false);
        vm.changeTab(HomeTab.send);
      },
      child: ResponsiveBuilder(
        builder: (sizingInformation) {
          return Scaffold(
            body: Row(
              children: [
                if (!sizingInformation.isMobile)
                  _TransferSidebar(
                    current: vm.currentTab,
                    compact: !sizingInformation.isDesktop,
                    onSelect: vm.changeTab,
                  ),
                Expanded(
                  child: SafeArea(
                    left: sizingInformation.isMobile,
                    child: Stack(
                      children: [
                        PageView(
                          controller: vm.controller,
                          physics: const NeverScrollableScrollPhysics(),
                          children: const [
                            ReceiveTab(),
                            SendTab(),
                            SettingsTab(),
                          ],
                        ),
                        if (_dragAndDropIndicator)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: ColoredBox(
                                color: Theme.of(context).colorScheme.surface.withValues(alpha: .96),
                                child: Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(24),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const NearbySignal(active: true, icon: Icons.file_upload_outlined, size: 96),
                                        const SizedBox(height: 12),
                                        Text(t.sendTab.placeItems, style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            bottomNavigationBar: sizingInformation.isMobile
                ? NavigationBar(
                    selectedIndex: vm.currentTab.index,
                    onDestinationSelected: (index) => vm.changeTab(HomeTab.values[index]),
                    destinations: HomeTab.values.map((tab) {
                      return NavigationDestination(icon: Icon(tab.icon), label: tab.label);
                    }).toList(),
                  )
                : null,
          );
        },
      ),
    );
  }
}

class _TransferSidebar extends StatelessWidget {
  final HomeTab current;
  final bool compact;
  final ValueChanged<HomeTab> onSelect;

  const _TransferSidebar({required this.current, required this.compact, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = nearbyAccent(context);
    return Container(
      width: compact ? 68 : 196,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: BorderDirectional(end: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SafeArea(
        child: ListView(
          padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 12, vertical: 18),
          children: [
            if (!compact)
              Padding(
                padding: const EdgeInsets.fromLTRB(9, 5, 6, 22),
                child: Text('LocalSend Receive', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              )
            else
              Padding(
                padding: const EdgeInsets.only(bottom: 19),
                child: Icon(Icons.sensors_rounded, color: accent),
              ),
            for (final tab in HomeTab.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Material(
                  color: tab == current ? accent.withValues(alpha: .14) : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                  child: Semantics(
                    selected: tab == current,
                    child: Tooltip(
                      message: tab.label,
                      excludeFromSemantics: !compact,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(9),
                        focusColor: accent.withValues(alpha: .18),
                        onTap: () => onSelect(tab),
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: compact ? 0 : 11, vertical: 13),
                          child: Row(
                            mainAxisAlignment: compact ? MainAxisAlignment.center : MainAxisAlignment.start,
                            children: [
                              Icon(tab.icon, color: tab == current ? accent : scheme.onSurfaceVariant, size: 20),
                              if (!compact) ...[
                                const SizedBox(width: 11),
                                Expanded(
                                  child: Text(
                                    tab.label,
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      color: tab == current ? accent : scheme.onSurface,
                                      fontWeight: tab == current ? FontWeight.w700 : FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
