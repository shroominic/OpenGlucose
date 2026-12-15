/// Pure classification for optional sensor discovery. No transport is used.
library;

import 'package:cgm_ble/cgm_ble.dart';
import 'package:cgm_cbio/cgm_cbio.dart' show CbioDiscovery, CbioUuids;
import 'package:cgm_core/cgm_core.dart';

/// A candidate family cannot establish a specific model or a wear session.
enum BetaSensorFamily {
  sibionics(
    'beta-check-sibionics',
    'SIBIONICS',
    _ServiceLayout(
      service: CbioUuids.service,
      receive: CbioUuids.receive,
      command: CbioUuids.command,
    ),
  ),
  anytime(
    'beta-check-anytime',
    'Yuwell Anytime',
    _ServiceLayout(
      service: '00001000-1212-efde-1523-785feabcd123',
      receive: '00001001-1212-efde-1523-785feabcd123',
      command: '00001002-1212-efde-1523-785feabcd123',
      allowWriteWithoutResponse: true,
    ),
  ),
  libre('beta-check-libre', 'FreeStyle Libre', null);

  const BetaSensorFamily(this.driverId, this.displayName, this._layout);

  /// Reserved for discovery. Never route this ID to a session driver.
  final String driverId;
  final String displayName;
  final _ServiceLayout? _layout;

  /// Whether an explicitly requested service layout check is available.
  bool get canCheck => _layout != null;

  static final _anytimeName = RegExp(r'^Anytime[0-9]{10}$');
  static const _libreService = '0000fde3-0000-1000-8000-00805f9b34fb';

  /// Match this family independently. The caller must discard ambiguous matches.
  ///
  /// Keep the returned routing keys in memory for this scan only. Do not
  /// persist a candidate as the active sensor or use it to resume history.
  DiscoveredSensor? discover(BleScanResult result) {
    if (result.deviceId.trim().isEmpty) return null;
    final matched = switch (this) {
      sibionics => const CbioDiscovery().mapScanResult(result) != null,
      anytime => _anytimeName.hasMatch(result.deviceName),
      libre =>
        result.serviceUuids.any(_isLibreService) ||
            result.serviceData.keys.any(_isLibreService),
    };
    if (!matched) return null;
    return DiscoveredSensor(
      driverId: driverId,
      deviceId: result.deviceId,
      displayName: displayName,
      storageKey: '$driverId:${result.deviceId}',
      rssi: result.rssi,
      capabilities: const CgmCapabilities(),
    );
  }

  static bool _isLibreService(String uuid) => _canonical(uuid) == _libreService;

  /// Inspect a supplied GATT table without accessing any characteristic value.
  /// A matching layout does not establish pairing or glucose support.
  bool matchesServices(List<BleService> services) =>
      _layout?.matches(services) ?? false;
}

String _canonical(String uuid) {
  final value = uuid.trim().toLowerCase();
  return switch (value.length) {
    4 => '0000$value-0000-1000-8000-00805f9b34fb',
    8 => '$value-0000-1000-8000-00805f9b34fb',
    _ => value,
  };
}

final class _ServiceLayout {
  const _ServiceLayout({
    required this.service,
    required this.receive,
    required this.command,
    this.allowWriteWithoutResponse = false,
  });

  final String service;
  final String receive;
  final String command;
  final bool allowWriteWithoutResponse;

  bool matches(List<BleService> services) {
    final target = services
        .where((entry) => _canonical(entry.uuid) == service)
        .singleOrNull;
    if (target == null) return false;

    // Both characteristics must belong to the same, unambiguous service.
    BleCharacteristicProperties? properties(String uuid) {
      final characteristic = target.characteristics
          .where((entry) => _canonical(entry.characteristicUuid) == uuid)
          .singleOrNull;
      if (characteristic == null ||
          _canonical(characteristic.serviceUuid) != service) {
        return null;
      }
      return characteristic.properties;
    }

    final input = properties(receive);
    final output = properties(command);
    return input != null &&
        (input.notify || input.indicate) &&
        output != null &&
        (output.write ||
            (allowWriteWithoutResponse && output.writeWithoutResponse));
  }
}
