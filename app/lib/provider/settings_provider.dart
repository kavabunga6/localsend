import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/persistence/color_mode.dart';
import 'package:localsend_app/model/persistence/quick_save_mode.dart';
import 'package:localsend_app/model/send_mode.dart';
import 'package:localsend_app/model/state/settings_state.dart';
import 'package:localsend_app/provider/device_info_provider.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/provider/window_dimensions_provider.dart';
import 'package:localsend_app/util/native/platform_check.dart';
import 'package:localsend_isolates/constants.dart';
import 'package:localsend_isolates/isolate.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:localsend_isolates/model/device_info_result.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:window_manager/window_manager.dart';

// Refena 3.5.0 skips onChanged in builds without an observer. Publish
// configuration explicitly, after persistence and before the caller resumes.
final settingsProvider = NotifierProvider<SettingsService, SettingsState>((ref) {
  return SettingsService(
    ref.read(persistenceProvider),
    syncNetwork: (next) {
      final raw = ref.read(deviceRawInfoProvider);
      ref
          .redux(parentIsolateProvider)
          .dispatch(
            IsolateSyncSettingsAction(
              alias: next.alias,
              port: next.port,
              deviceInfo: DeviceInfoResult(
                deviceType: next.deviceType ?? raw.deviceType,
                deviceModel: next.deviceModel ?? raw.deviceModel,
                androidSdkInt: raw.androidSdkInt,
              ),
              networkWhitelist: next.networkWhitelist,
              networkBlacklist: next.networkBlacklist,
              multicastGroup: next.multicastGroup,
              discoveryTimeout: next.discoveryTimeout,
            ),
          );
    },
  );
});

class SettingsService extends PureNotifier<SettingsState> {
  final PersistenceService _persistence;
  final void Function(SettingsState)? _syncNetwork;

  SettingsService(this._persistence, {void Function(SettingsState)? syncNetwork}) : _syncNetwork = syncNetwork;

  @override
  String describeState(SettingsState state) => 'SettingsState(port: ${state.port}, https: ${state.https})';

  @override
  SettingsState init() => SettingsState(
    showToken: _persistence.getShowToken(),
    alias: _persistence.getAlias(),
    theme: _persistence.getTheme(),
    colorMode: _persistence.getColorMode(),
    customColor: _persistence.getCustomColor(),
    locale: _persistence.getLocale(),
    port: switch (_persistence.getPort()) {
      final port when port > 0 && port <= 65535 => port,
      _ => defaultPort,
    },
    networkWhitelist: _persistence.getNetworkWhitelist(),
    networkBlacklist: _persistence.getNetworkBlacklist(),
    multicastGroup: _persistence.getMulticastGroup(),
    destination: _persistence.getDestination(),
    saveToGallery: _persistence.isSaveToGallery(),
    saveToHistory: _persistence.isSaveToHistory(),
    quickSave: false,
    quickSaveFromFavorites: false,
    receivePin: _persistence.getReceivePin(),
    autoFinish: _persistence.isAutoFinish(),
    minimizeToTray: _persistence.isMinimizeToTray(),
    https: true,
    sendMode: _persistence.getSendMode(),
    saveWindowPlacement: _persistence.getSaveWindowPlacement(),
    alwaysOnTop: _persistence.getAlwaysOnTop(),
    enableAnimations: _persistence.getEnableAnimations(),
    deviceType: _persistence.getDeviceType(),
    deviceModel: _persistence.getDeviceModel(),
    shareViaLinkAutoAccept: _persistence.getShareViaLinkAutoAccept(),
    receiveViaLinkAutoAccept: _persistence.getReceiveViaLinkAutoAccept(),
    createChecksums: _persistence.getCreateChecksums(),
    verifyChecksums: _persistence.getVerifyChecksums(),
    discoveryTimeout: _persistence.getDiscoveryTimeout(),
    advancedSettings: _persistence.getAdvancedSettingsEnabled(),
  );

  Future<void> setAlias(String? alias) async {
    await _persistence.setAlias(alias);
    state = state.copyWith(
      alias: _persistence.getAlias(),
    );
    _syncNetwork?.call(state);
  }

  Future<void> setTheme(ThemeMode theme) async {
    await _persistence.setTheme(theme);
    state = state.copyWith(
      theme: theme,
    );
  }

  Future<void> setColorMode(ColorMode mode) async {
    await _persistence.setColorMode(mode);
    state = state.copyWith(
      colorMode: mode,
    );
  }

  Future<void> setCustomColor(Color color) async {
    await _persistence.setCustomColor(color);
    state = state.copyWith(
      customColor: color,
    );
  }

  Future<void> setAdvancedSettingsEnabled(bool isEnabled) async {
    await _persistence.setAdvancedSettingsEnabled(isEnabled);
    state = state.copyWith(
      advancedSettings: isEnabled,
    );
  }

  Future<void> setLocale(AppLocale? locale) async {
    await _persistence.setLocale(locale);
    state = state.copyWith(
      locale: locale,
    );
  }

  Future<void> setPort(int port) async {
    if (port <= 0 || port > 65535) return;
    await _persistence.setPort(port);
    state = state.copyWith(
      port: port,
    );
    _syncNetwork?.call(state);
  }

  Future<void> setNetworkWhitelist(List<String>? whitelist) async {
    await _persistence.setNetworkWhitelist(whitelist);
    state = state.copyWith(
      networkWhitelist: whitelist,
    );
    _syncNetwork?.call(state);
  }

  Future<void> setNetworkBlacklist(List<String>? blacklist) async {
    await _persistence.setNetworkBlacklist(blacklist);
    state = state.copyWith(
      networkBlacklist: blacklist,
    );
    _syncNetwork?.call(state);
  }

  Future<void> setDiscoveryTimeout(int timeout) async {
    if (timeout <= 0) return;
    await _persistence.setDiscoveryTimeout(timeout);
    state = state.copyWith(
      discoveryTimeout: timeout,
    );
    _syncNetwork?.call(state);
  }

  Future<void> setMulticastGroup(String group) async {
    await _persistence.setMulticastGroup(group);
    state = state.copyWith(
      multicastGroup: group,
    );
    _syncNetwork?.call(state);
  }

  Future<void> setDestination(String? destination) async {
    await _persistence.setDestination(destination);
    state = state.copyWith(
      destination: destination,
    );
  }

  Future<void> setSaveToGallery(bool saveToGallery) async {
    await _persistence.setSaveToGallery(saveToGallery);
    state = state.copyWith(
      saveToGallery: saveToGallery,
    );
  }

  Future<void> setSaveToHistory(bool saveToHistory) async {
    await _persistence.setSaveToHistory(saveToHistory);
    state = state.copyWith(
      saveToHistory: saveToHistory,
    );
  }

  Future<void> setQuickSave(bool quickSave) async {
    final old = _persistence.getQuickSave();
    final QuickSaveMode mode;
    if (quickSave) {
      mode = QuickSaveMode.on;
    } else {
      mode = old == QuickSaveMode.on ? QuickSaveMode.off : old;
    }
    await _setQuickSaveMode(mode);
  }

  Future<void> setQuickSaveFromFavorites(bool quickSaveFromFavorites) async {
    final old = _persistence.getQuickSave();
    final QuickSaveMode mode;
    if (quickSaveFromFavorites) {
      mode = QuickSaveMode.paired;
    } else {
      mode = old == QuickSaveMode.paired ? QuickSaveMode.off : old;
    }
    await _setQuickSaveMode(mode);
  }

  Future<void> _setQuickSaveMode(QuickSaveMode mode) async {
    await _persistence.setQuickSave(mode);
    state = state.copyWith(
      quickSave: mode == QuickSaveMode.on,
      quickSaveFromFavorites: mode == QuickSaveMode.paired,
    );
  }

  Future<void> setReceivePin(String? receivePin) async {
    await _persistence.setReceivePin(receivePin);
    state = state.copyWith(
      receivePin: receivePin,
    );
  }

  Future<void> setAutoFinish(bool autoFinish) async {
    await _persistence.setAutoFinish(autoFinish);
    state = state.copyWith(
      autoFinish: autoFinish,
    );
  }

  Future<void> setMinimizeToTray(bool minimizeToTray) async {
    await _persistence.setMinimizeToTray(minimizeToTray);
    state = state.copyWith(
      minimizeToTray: minimizeToTray,
    );
  }

  Future<void> setHttps(bool https) async {
    if (!https) return;
    await _persistence.setHttps(https);
    state = state.copyWith(
      https: https,
    );
  }

  Future<void> setSendMode(SendMode mode) async {
    await _persistence.setSendMode(mode);
    state = state.copyWith(
      sendMode: mode,
    );
  }

  Future<void> setSaveWindowPlacement(bool savePlacement) async {
    await WindowDimensionsController(_persistence).configureWindowFrameAutosave(enabled: savePlacement);
    await _persistence.setSaveWindowPlacement(savePlacement);
    state = state.copyWith(
      saveWindowPlacement: savePlacement,
    );
  }

  Future<void> setAlwaysOnTop(bool alwaysOnTop) async {
    if (!checkPlatformIsNotWaylandDesktop()) return;
    if (checkPlatformIsDesktop()) {
      await windowManager.setAlwaysOnTop(alwaysOnTop);
    }
    await _persistence.setAlwaysOnTop(alwaysOnTop);
    state = state.copyWith(alwaysOnTop: alwaysOnTop);
  }

  Future<void> setEnableAnimations(bool enableAnimations) async {
    await _persistence.setEnableAnimations(enableAnimations);
    state = state.copyWith(
      enableAnimations: enableAnimations,
    );
  }

  Future<void> setDeviceType(DeviceType deviceType) async {
    await _persistence.setDeviceType(deviceType);
    state = state.copyWith(
      deviceType: deviceType,
    );
    _syncNetwork?.call(state);
  }

  Future<void> setDeviceModel(String deviceModel) async {
    await _persistence.setDeviceModel(deviceModel);
    state = state.copyWith(
      deviceModel: deviceModel,
    );
    _syncNetwork?.call(state);
  }

  Future<void> setShareViaLinkAutoAccept(bool shareViaLinkAutoAccept) async {
    await _persistence.setShareViaLinkAutoAccept(shareViaLinkAutoAccept);

    state = state.copyWith(
      shareViaLinkAutoAccept: shareViaLinkAutoAccept,
    );
  }

  Future<void> setReceiveViaLinkAutoAccept(bool receiveViaLinkAutoAccept) async {
    await _persistence.setReceiveViaLinkAutoAccept(receiveViaLinkAutoAccept);

    state = state.copyWith(
      receiveViaLinkAutoAccept: receiveViaLinkAutoAccept,
    );
  }

  Future<void> setCreateChecksums(bool createChecksums) async {
    await _persistence.setCreateChecksums(createChecksums);
    state = state.copyWith(
      createChecksums: createChecksums,
    );
  }

  Future<void> setVerifyChecksums(bool verifyChecksums) async {
    await _persistence.setVerifyChecksums(verifyChecksums);
    state = state.copyWith(
      verifyChecksums: verifyChecksums,
    );
  }
}
