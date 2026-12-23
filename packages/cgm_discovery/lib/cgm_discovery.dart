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
  bool matchesServices(List<BleService> services) {
    final layout = _layout;
    if (layout == null || !layout.matches(services)) return false;
    // A device can advertise one service then expose a different combination
    // after connecting. Do not resolve competing families by priority.
    return !services.any((service) {
      final id = _canonical(service.uuid);
      return id == _libreService ||
          values.any((other) => other != this && other._layout?.service == id);
    });
  }

  /// Identify an optional set of standard, readable Device Information
  /// characteristics on the same link. Never return serial or system IDs.
  ///
  /// The caller owns the connection. Ambiguous attributes, or a missing model
  /// number, leave the check at service-layout evidence only.
  BetaDeviceInformation? deviceInformation(List<BleService> services) {
    if (!matchesServices(services)) return null;
    final service = services
        .where((s) => _canonical(s.uuid) == _dis)
        .singleOrNull;
    if (service == null) return null;
    BleCharacteristicRef? model, manufacturer, firmware;
    for (final ref in service.characteristics) {
      final id = _canonical(ref.characteristicUuid);
      if (id != _model &&
          id != _manufacturer &&
          !(this == anytime && id == _firmware)) {
        continue;
      }
      if (_canonical(ref.serviceUuid) != _dis || !ref.properties.read) {
        return null;
      }
      if (id == _model) {
        if (model != null) return null;
        model = ref;
      } else if (id == _manufacturer) {
        if (manufacturer != null) return null;
        manufacturer = ref;
      } else {
        if (firmware != null) return null;
        firmware = ref;
      }
    }
    if (model == null) return null;
    return BetaDeviceInformation._(this, model, manufacturer, firmware);
  }
}

const _dis = '0000180a-0000-1000-8000-00805f9b34fb';
const _model = '00002a24-0000-1000-8000-00805f9b34fb';
const _manufacturer = '00002a29-0000-1000-8000-00805f9b34fb';
const _firmware = '00002a26-0000-1000-8000-00805f9b34fb';

/// Fixed, self-reported labels, never authentication or decoder selection.
enum BetaSensorModel {
  sibionicsGs1('SIBIONICS GS1'),
  sibionicsGs3('SIBIONICS GS3'),
  anytime5p('Yuwell Anytime 5P'),
  anytime5pV1140('Yuwell Anytime 5P · V1140'),
  anytime5pV1150('Yuwell Anytime 5P · V1150');

  const BetaSensorModel(this.label);
  final String label;
}

/// Read plan and pure parser for optional Bluetooth Device Information.
/// No attribute values are retained. Only exact, public labels can escape.
final class BetaDeviceInformation {
  const BetaDeviceInformation._(
    this._family,
    this.model,
    this.manufacturer,
    this.firmware,
  );

  final BetaSensorFamily _family;
  final BleCharacteristicRef model;
  final BleCharacteristicRef? manufacturer;
  final BleCharacteristicRef? firmware;

  /// Only classify a model on its own service layout. If the peripheral
  /// reports a manufacturer it must agree. CT5 alone cannot identify a 5P.
  /// A software revision is never treated as firmware.
  BetaSensorModel? classify({
    required List<int> modelBytes,
    List<int>? manufacturerBytes,
    List<int>? firmwareBytes,
  }) {
    if ((manufacturer == null) != (manufacturerBytes == null)) return null;
    final maker = _label(manufacturerBytes);
    final name = _label(modelBytes);
    switch (_family) {
      case BetaSensorFamily.sibionics:
        if (manufacturer != null &&
            maker != 'SIBIONICS' &&
            maker != 'Sibionics') {
          return null;
        }
        return switch (name) {
          'GS1' || 'SIBIONICS GS1' => BetaSensorModel.sibionicsGs1,
          'GS3' || 'SIBIONICS GS3' => BetaSensorModel.sibionicsGs3,
          _ => null,
        };
      case BetaSensorFamily.anytime:
        if (manufacturer != null && maker != 'YUWELL' && maker != 'Yuwell') {
          return null;
        }
        if (name != '5P' &&
            name != 'Anytime 5P' &&
            name != 'Yuwell Anytime 5P') {
          return null;
        }
        return switch (firmware == null ? null : _label(firmwareBytes)) {
          'V1140' => BetaSensorModel.anytime5pV1140,
          'V1150' => BetaSensorModel.anytime5pV1150,
          _ => BetaSensorModel.anytime5p,
        };
      case BetaSensorFamily.libre:
        return null;
    }
  }

  static String? _label(List<int>? bytes) {
    if (bytes == null ||
        bytes.isEmpty ||
        bytes.length > 32 ||
        bytes.any((byte) => byte < 0x20 || byte > 0x7e)) {
      return null;
    }
    return String.fromCharCodes(bytes);
  }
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
