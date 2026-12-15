import 'package:cgm_core/cgm_core.dart';

/// The legacy protocol accepts a contiguous history indexed by elapsed minute.
/// Other drivers own their cursors and receive no serialized history by default.
enum HistoryResume { driverManaged, sensorMinute }

/// Connect-time permissions are separate from live session capabilities.
/// A new registration cannot activate or silently reconnect by default.
final class SensorDriverPolicy {
  const SensorDriverPolicy({
    this.automaticReconnect = false,
    this.allowActivation = false,
    this.historyResume = HistoryResume.driverManaged,
    this.labelIdentity,
  });

  static const aidex = SensorDriverPolicy(
    automaticReconnect: true,
    allowActivation: true,
    historyResume: HistoryResume.sensorMinute,
    labelIdentity: _aidexLabelIdentity,
  );

  final bool automaticReconnect;
  final bool allowActivation;
  final HistoryResume historyResume;

  /// A driver must recognize the full printed serial before the user can
  /// select one of several nearby sensors. A Bluetooth address never qualifies.
  final ({String family, String serial})? Function(DiscoveredSensor)?
  labelIdentity;
}

final _transmitter = RegExp(r'^(AiDEX|AIDEX|LinX)-([A-Za-z0-9]{10})$');

({String family, String serial})? _aidexLabelIdentity(DiscoveredSensor sensor) {
  final found = _transmitter.firstMatch(sensor.displayName.trim());
  final serial = found?.group(2)?.toUpperCase();
  return serial != null &&
          serial == sensor.metadata['serial'] &&
          sensor.storageKey == 'serial:$serial'
      ? (family: found!.group(1) == 'LinX' ? 'LinX' : 'AiDEX', serial: serial)
      : null;
}

const aidexSensorLifetime = Duration(days: 15);

/// Only older AiDEX and matching demo records have a known default duration.
Duration? sensorLifetime(CgmSessionInfo info, String driverId) {
  final minutes = info.expectedLifetimeMinutes;
  if (minutes != null) return Duration(minutes: minutes);
  return switch (driverId) {
    'aidex' || 'demo-aidex' || 'demo' => aidexSensorLifetime,
    _ => null,
  };
}
