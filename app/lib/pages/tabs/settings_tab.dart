import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/persistence/color_mode.dart';
import 'package:localsend_app/pages/about/about_page.dart';
import 'package:localsend_app/pages/changelog_page.dart';
import 'package:localsend_app/pages/donation/donation_page.dart';
import 'package:localsend_app/pages/settings/network_interfaces_page.dart';
import 'package:localsend_app/pages/tabs/settings_tab_controller.dart';
import 'package:localsend_app/pages/tabs/settings_tab_vm.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/provider/settings_provider.dart';
import 'package:localsend_app/provider/version_provider.dart';
import 'package:localsend_app/util/alias_generator.dart';
import 'package:localsend_app/util/device_alias.dart';
import 'package:localsend_app/util/device_type_ext.dart';
import 'package:localsend_app/util/i18n.dart';
import 'package:localsend_app/util/native/macos_channel.dart';
import 'package:localsend_app/util/native/pick_directory_path.dart';
import 'package:localsend_app/util/native/platform_check.dart';
import 'package:localsend_app/util/receive_strings.dart';
import 'package:localsend_app/util/ui/snackbar.dart';
import 'package:localsend_app/widget/custom_dropdown_button.dart';
import 'package:localsend_app/widget/dialogs/pin_dialog.dart';
import 'package:localsend_app/widget/dialogs/text_field_tv.dart';
import 'package:localsend_app/widget/dialogs/text_field_with_actions.dart';
import 'package:localsend_app/widget/nearby_transfer_surface.dart';
import 'package:localsend_app/widget/receive_trust_tile.dart';
import 'package:localsend_app/widget/responsive_list_view.dart';
import 'package:localsend_app/widget/settings_surface.dart';
import 'package:localsend_isolates/constants.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';
import 'package:url_launcher/url_launcher.dart';

class SettingsTab extends StatelessWidget {
  const SettingsTab();

  @override
  Widget build(BuildContext context) {
    return ViewModelBuilder(
      provider: (ref) => settingsTabControllerProvider,
      builder: (context, vm) => SettingsContent(vm: vm),
    );
  }
}

class SettingsContent extends StatelessWidget {
  final SettingsTabVm vm;
  final Future<String?> Function() chooseFolder;

  const SettingsContent({required this.vm, this.chooseFolder = pickDirectoryPath, super.key});

  @override
  Widget build(BuildContext context) {
    final ref = context.ref;
    final strings = ReceiveStrings(context);
    return ResponsiveListView(
      maxWidth: 720,
      padding: const EdgeInsets.fromLTRB(15, 14, 15, 20),
      tabletPadding: const EdgeInsets.fromLTRB(24, 16, 24, 26),
      children: [
        Text(
          t.settingsTab.title,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 22),
        SettingsGroup(
          title: strings.thisDevice,
          icon: Icons.devices_outlined,
          children: [
            SettingsControl(
              label: t.settingsTab.network.alias,
              child: TextFieldWithActions(
                name: t.settingsTab.network.alias,
                controller: vm.aliasController,
                allowEmpty: false,
                onSubmitted: (confirmedAlias) async {
                  final current = ref.read(persistenceProvider);
                  final systemAlias = current.getSystemAlias();
                  final alias = normalizeDeviceAlias(confirmedAlias) ?? systemAlias;
                  vm.aliasController.text = alias;
                  await ref.notifier(settingsProvider).setAlias(alias == systemAlias ? null : alias);
                },
                actions: [
                  Tooltip(
                    message: t.settingsTab.network.generateRandomAlias,
                    child: IconButton(
                      onPressed: () {
                        final randomAlias = generateRandomAlias();
                        vm.aliasController.text = randomAlias;
                      },
                      icon: const Icon(Icons.casino),
                    ),
                  ),
                  Tooltip(
                    message: t.settingsTab.network.useSystemName,
                    child: IconButton(
                      onPressed: () => vm.aliasController.text = ref.read(persistenceProvider).getSystemAlias(),
                      icon: const Icon(Icons.desktop_windows_rounded),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        SettingsGroup(
          title: t.settingsTab.receive.title,
          icon: Icons.sensors_rounded,
          children: [
            if (checkPlatformWithFileSystem()) ...[
              SettingsLink(
                label: t.settingsTab.receive.destination,
                value: vm.settings.destination ?? t.settingsTab.receive.downloads,
                tooltipValue: vm.settings.destination,
                icon: Icons.folder_open_outlined,
                onTap: () async {
                  final service = ref.notifier(settingsProvider);
                  try {
                    final directory = await chooseFolder();
                    if (directory == null || directory == vm.settings.destination) return;
                    if (defaultTargetPlatform == TargetPlatform.macOS) {
                      await persistDestinationFolderAccess(directory);
                    }
                    await service.setDestination(directory);
                  } catch (_) {
                    if (context.mounted) context.showSnackBar(strings.failed);
                  }
                },
              ),
              if (vm.settings.destination != null)
                SettingsLink(
                  label: strings.resetFolder,
                  icon: Icons.restart_alt_rounded,
                  onTap: () async {
                    final service = ref.notifier(settingsProvider);
                    try {
                      if (defaultTargetPlatform == TargetPlatform.macOS) {
                        await removeExistingDestinationAccess();
                      }
                      await service.setDestination(null);
                    } catch (_) {
                      if (context.mounted) context.showSnackBar(strings.failed);
                    }
                  },
                ),
            ],
            const ReceiveTrustTile(),
            SettingsSwitch(
              label: t.settingsTab.receive.requirePin,
              value: vm.settings.receivePin != null,
              onChanged: (b) async {
                final currentPIN = vm.settings.receivePin;
                if (currentPIN != null) {
                  await ref.notifier(settingsProvider).setReceivePin(null);
                } else {
                  final String? newPin = await showDialog<String>(
                    context: context,
                    builder: (_) => const PinDialog(
                      obscureText: false,
                      generateRandom: false,
                    ),
                  );

                  if (newPin != null && newPin.isNotEmpty) {
                    await ref.notifier(settingsProvider).setReceivePin(newPin);
                  }
                }
              },
            ),
            if (checkPlatformWithGallery())
              SettingsSwitch(
                label: t.settingsTab.receive.saveToGallery,
                value: vm.settings.saveToGallery,
                onChanged: (b) async {
                  await ref.notifier(settingsProvider).setSaveToGallery(b);
                },
              ),
            SettingsSwitch(
              label: t.settingsTab.receive.autoFinish,
              value: vm.settings.autoFinish,
              onChanged: (b) async {
                await ref.notifier(settingsProvider).setAutoFinish(b);
              },
            ),
            SettingsSwitch(
              label: t.settingsTab.receive.saveToHistory,
              value: vm.settings.saveToHistory,
              onChanged: (b) async {
                await ref.notifier(settingsProvider).setSaveToHistory(b);
              },
            ),
            if (vm.advanced)
              SettingsSwitch(
                label: t.settingsTab.receive.verifyChecksums,
                value: vm.settings.verifyChecksums,
                onChanged: (b) async {
                  await ref.notifier(settingsProvider).setVerifyChecksums(b);
                },
              ),
          ],
        ),
        SettingsGroup(
          title: strings.appearance,
          icon: Icons.palette_outlined,
          children: [
            SettingsControl(
              label: t.settingsTab.general.brightness,
              child: CustomDropdownButton<ThemeMode>(
                value: vm.settings.theme,
                items: vm.themeModes.map((theme) {
                  return DropdownMenuItem(
                    value: theme,
                    alignment: Alignment.center,
                    child: Text(theme.humanName),
                  );
                }).toList(),
                onChanged: (theme) => vm.onChangeTheme(context, theme),
              ),
            ),
            SettingsControl(
              label: t.settingsTab.general.color,
              child: CustomDropdownButton<ColorMode>(
                value: vm.settings.colorMode,
                items: vm.colorModes.map((colorMode) {
                  return DropdownMenuItem(
                    value: colorMode,
                    alignment: Alignment.center,
                    child: Text(colorMode.humanName, overflow: TextOverflow.ellipsis),
                  );
                }).toList(),
                onChanged: (colorMode) => vm.onChangeColorMode(context, colorMode),
              ),
            ),
            SettingsLink(
              label: t.settingsTab.general.language,
              value: vm.settings.locale?.getLocaleName() ?? t.settingsTab.general.languageOptions.system,
              onTap: () => vm.onTapLanguage(context),
            ),
            SettingsSwitch(
              label: t.settingsTab.general.animations,
              value: vm.settings.enableAnimations,
              onChanged: (b) async {
                await ref.notifier(settingsProvider).setEnableAnimations(b);
              },
            ),
          ],
        ),
        SettingsGroup(
          title: strings.controls,
          icon: Icons.tune_rounded,
          children: [
            SettingsSwitch(
              label: t.settingsTab.advancedSettings,
              description: strings.advancedHint,
              value: vm.advanced,
              onChanged: (enabled) async {
                vm.onTapAdvanced(enabled);
                await ref.notifier(settingsProvider).setAdvancedSettingsEnabled(enabled);
              },
            ),
          ],
        ),
        if (checkPlatformIsDesktop())
          SettingsGroup(
            title: strings.window,
            icon: Icons.web_asset_outlined,
            children: [
              SettingsSwitch(
                label: t.settingsTab.general.alwaysOnTop,
                value: checkPlatformIsNotWaylandDesktop() && vm.settings.alwaysOnTop,
                description: checkPlatformIsNotWaylandDesktop() ? null : t.settingsTab.general.alwaysOnTopUnavailable,
                onChanged: checkPlatformIsNotWaylandDesktop()
                    ? (b) async {
                        await ref.notifier(settingsProvider).setAlwaysOnTop(b);
                      }
                    : null,
              ),

              /// Wayland does window position handling, so there's no need for it. See [https://github.com/localsend/localsend/issues/544]
              if (vm.advanced && checkPlatformIsNotWaylandDesktop())
                SettingsSwitch(
                  label: defaultTargetPlatform == TargetPlatform.windows
                      ? t.settingsTab.general.saveWindowPlacementWindows
                      : t.settingsTab.general.saveWindowPlacement,
                  value: vm.settings.saveWindowPlacement,
                  onChanged: (b) async {
                    await ref.notifier(settingsProvider).setSaveWindowPlacement(b);
                  },
                ),
              if (checkPlatformHasTray()) ...[
                SettingsSwitch(
                  label: t.settingsTab.general.minimizeToTray,
                  value: vm.settings.minimizeToTray,
                  onChanged: (b) async {
                    await ref.notifier(settingsProvider).setMinimizeToTray(b);
                  },
                ),
              ],
              if (checkPlatformIsDesktop()) ...[
                SettingsSwitch(
                  label: t.settingsTab.general.launchAtStartup,
                  value: vm.autoStart,
                  onChanged: (_) => vm.onToggleAutoStart(context),
                ),
                Visibility(
                  visible: vm.autoStart,
                  maintainAnimation: true,
                  maintainState: true,
                  child: AnimatedOpacity(
                    opacity: vm.autoStart ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 500),
                    child: SettingsSwitch(
                      label: t.settingsTab.general.launchMinimized,
                      value: vm.autoStartLaunchHidden,
                      onChanged: (_) => vm.onToggleAutoStartLaunchHidden(context),
                    ),
                  ),
                ),
              ],
              if (vm.advanced && checkPlatform([TargetPlatform.windows])) ...[
                SettingsSwitch(
                  label: t.settingsTab.general.showInContextMenu,
                  value: vm.showInContextMenu,
                  onChanged: (_) => vm.onToggleShowInContextMenu(context),
                ),
              ],
              if (vm.advanced && checkPlatform([TargetPlatform.linux])) ...[
                SettingsSwitch(
                  label: t.settingsTab.general.softwareRendering,
                  description: t.settingsTab.general.softwareRenderingDescription,
                  value: vm.softwareRendering,
                  onChanged: (_) => vm.onToggleSoftwareRendering(context),
                ),
              ],
            ],
          ),
        if (vm.advanced)
          SettingsGroup(
            title: t.settingsTab.network.title,
            icon: Icons.lan_outlined,
            children: [
              SettingsControl(
                label: t.settingsTab.network.deviceType,
                child: CustomDropdownButton<DeviceType>(
                  value: vm.deviceInfo.deviceType,
                  items: DeviceType.values.map((type) {
                    return DropdownMenuItem(
                      value: type,
                      alignment: Alignment.center,
                      child: Icon(type.icon),
                    );
                  }).toList(),
                  onChanged: (type) async {
                    await ref.notifier(settingsProvider).setDeviceType(type);
                  },
                ),
              ),
              SettingsControl(
                label: t.settingsTab.network.deviceModel,
                child: TextFieldTv(
                  name: t.settingsTab.network.deviceModel,
                  controller: vm.deviceModelController,
                  onChanged: (s) async {
                    await ref.notifier(settingsProvider).setDeviceModel(s);
                  },
                ),
              ),
              SettingsControl(
                label: t.settingsTab.network.port,
                child: TextFieldTv(
                  name: t.settingsTab.network.port,
                  controller: vm.portController,
                  onChanged: (s) async {
                    final port = int.tryParse(s);
                    if (port != null) {
                      await ref.notifier(settingsProvider).setPort(port);
                    }
                  },
                ),
              ),
              SettingsLink(
                label: t.settingsTab.network.network,
                value: switch (vm.settings.networkWhitelist != null || vm.settings.networkBlacklist != null) {
                  true => t.settingsTab.network.networkOptions.filtered,
                  false => t.settingsTab.network.networkOptions.all,
                },
                onTap: () async {
                  await context.push(() => const NetworkInterfacesPage());
                },
              ),
              SettingsControl(
                label: t.settingsTab.network.discoveryTimeout,
                child: TextFieldTv(
                  name: t.settingsTab.network.discoveryTimeout,
                  controller: vm.timeoutController,
                  onChanged: (s) async {
                    final timeout = int.tryParse(s);
                    if (timeout != null) {
                      await ref.notifier(settingsProvider).setDiscoveryTimeout(timeout);
                    }
                  },
                ),
              ),
              SettingsControl(
                label: t.settingsTab.network.multicastGroup,
                child: TextFieldTv(
                  name: t.settingsTab.network.multicastGroup,
                  controller: vm.multicastController,
                  onChanged: (s) async {
                    await ref.notifier(settingsProvider).setMulticastGroup(s);
                  },
                ),
              ),
              if (vm.settings.port != defaultPort) _SettingsNotice(t.settingsTab.network.portWarning(defaultPort: defaultPort)),
              if (vm.settings.multicastGroup != defaultMulticastGroup)
                _SettingsNotice(t.settingsTab.network.multicastGroupWarning(defaultMulticast: defaultMulticastGroup)),
            ],
          ),
        if (vm.advanced)
          SettingsGroup(
            title: t.settingsTab.send.title,
            icon: Icons.arrow_upward_rounded,
            children: [
              SettingsSwitch(
                label: t.settingsTab.send.createChecksums,
                value: vm.settings.createChecksums,
                onChanged: (b) async {
                  await ref.notifier(settingsProvider).setCreateChecksums(b);
                },
              ),
            ],
          ),
        SettingsGroup(
          title: t.settingsTab.other.title,
          icon: Icons.info_outline,
          children: [
            SettingsLink(
              label: t.aboutPage.title,
              value: ref.watch(versionProvider).maybeWhen(data: (version) => version.combinedString, orElse: () => null),
              onTap: () async {
                await context.push(() => const AboutPage());
              },
            ),
            SettingsLink(
              label: t.settingsTab.other.support,
              onTap: () async {
                await context.push(() => const DonationPage());
              },
            ),
            SettingsLink(
              label: t.settingsTab.other.privacyPolicy,
              onTap: () async {
                await launchUrl(
                  Uri.parse('https://localsend.org/privacy'),
                  mode: LaunchMode.externalApplication,
                );
              },
            ),
            if (checkPlatform([TargetPlatform.iOS, TargetPlatform.macOS]))
              SettingsLink(
                label: t.settingsTab.other.termsOfUse,
                onTap: () async {
                  await launchUrl(
                    Uri.parse('https://www.apple.com/legal/internet-services/itunes/dev/stdeula/'),
                    mode: LaunchMode.externalApplication,
                  );
                },
              ),
            SettingsLink(
              label: t.changelogPage.title,
              icon: Icons.history_rounded,
              onTap: () async => context.push(() => const ChangelogPage()),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Text(
            '© ${DateTime.now().year} Tien Do Nam',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}

class _SettingsNotice extends StatelessWidget {
  final String message;
  const _SettingsNotice(this.message);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Icon(Icons.info_outline, size: 18, color: nearbyAccent(context)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(message, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ),
        ],
      ),
    );
  }
}

extension on ThemeMode {
  String get humanName {
    switch (this) {
      case ThemeMode.system:
        return t.settingsTab.general.brightnessOptions.system;
      case ThemeMode.light:
        return t.settingsTab.general.brightnessOptions.light;
      case ThemeMode.dark:
        return t.settingsTab.general.brightnessOptions.dark;
    }
  }
}

extension on ColorMode {
  String get humanName {
    return switch (this) {
      ColorMode.system => t.settingsTab.general.colorOptions.system,
      ColorMode.localsend => t.appName,
      ColorMode.oled => t.settingsTab.general.colorOptions.oled,
      ColorMode.yaru => 'Yaru',
      ColorMode.custom => t.settingsTab.general.colorOptions.custom,
    };
  }
}
