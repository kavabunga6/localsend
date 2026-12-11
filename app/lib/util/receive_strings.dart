import 'package:flutter/widgets.dart';

/// Localized text for the fork; other locales fall back to English.
class ReceiveStrings {
  final bool _ru;
  ReceiveStrings(BuildContext context) : _ru = Localizations.localeOf(context).languageCode == 'ru';

  String get noDevices => _ru ? 'Пока нет получателей' : 'No receivers nearby';
  String get openReceive => _ru ? 'Откройте «Приём» на другом устройстве в этой сети.' : 'Open Receive on another device on this network.';
  String get connectionDetails => _ru ? 'Параметры подключения' : 'Connection details';
  String get waiting => _ru ? 'Приём включён' : 'Ready to receive';
  String get scope => _ru
      ? 'Оставьте вкладку «Приём» открытой. Выход с вкладки прерывает передачу.'
      : 'Keep the Receive tab open. Leaving it interrupts the transfer.';
  String get pairing => _ru
      ? 'Для автоприёма при первом запросе откройте «Проверка» и сравните значки на обоих устройствах.'
      : 'To enable automatic receipt, open Verify on the first request and compare the icons on both devices.';
  String get confirm => _ru ? 'Совпадают. Принимать файлы автоматически' : 'They match. Accept future files automatically';
  String get trusted => _ru ? 'Автоприём с проверенных устройств' : 'Auto-accept from verified devices';
  String get forget => _ru ? 'Забыть все устройства' : 'Forget all devices';
  String get retry => _ru ? 'Повторить подключение' : 'Retry connection';
  String get failed => _ru ? 'Не удалось сохранить настройку' : 'Could not save this setting';
}
