import 'package:flutter_test/flutter_test.dart';
import 'package:localsend_app/util/device_alias.dart';

void main() {
  test('defaults to the current system name', () {
    expect(resolveDeviceAlias(systemName: '  My   Windows PC ', platformName: 'Windows'), 'My Windows PC');
  });

  test('preserves both manual and previously stored aliases', () {
    expect(resolveDeviceAlias(savedAlias: 'Мой Mac', systemName: 'MacBook Pro', platformName: 'Mac'), 'Мой Mac');
  });

  test('uses platform name when a system identifier is unavailable', () {
    expect(resolveDeviceAlias(savedAlias: ' ', systemName: '\u0000\u202e', platformName: 'Android'), 'Android');
  });

  test('removes unsafe formatting and never cuts a Unicode scalar in half', () {
    expect(normalizeDeviceAlias('Mac\r\nBook\u202e'), 'Mac Book');
    expect(normalizeDeviceAlias(List.filled(65, '🪐').join()), List.filled(64, '🪐').join());
  });
}
