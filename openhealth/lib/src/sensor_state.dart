import 'dart:convert';

import 'package:cgm_core/cgm_core.dart';

/// A Bluetooth address can change and different protocols can use the same
/// storage key. Persist only the stable pair. Encoding is not encryption.
String encodedSensorStateIdentity(String driverId, String storageKey) =>
    base64Url
        .encode(utf8.encode(jsonEncode([driverId, storageKey])))
        .replaceAll('=', '');

String _stateSuffix(String driverId, String storageKey) => switch (driverId) {
  'aidex' || 'demo-aidex' => storageKey,
  _ => 'v2.${encodedSensorStateIdentity(driverId, storageKey)}',
};

String sensorTransferKey(String driverId, String storageKey) =>
    'openHealth.bondTransfer.${_stateSuffix(driverId, storageKey)}';

/// Reject extra fields and normalize the two counters. Never carry arbitrary
/// discovery metadata, payloads or commands into the recovery record.
String? validatedFaultBoundary(Object? encoded) {
  if (encoded is! String || encoded.length > 96) return null;
  try {
    final value = jsonDecode(encoded);
    if (value is! Map<String, Object?> || value.length != 2) return null;
    final start = value['startUtcMs'];
    final minute = value['minute'];
    // A null start preserves the fault until the driver can verify the wear.
    if (!value.containsKey('startUtcMs') ||
        (start != null &&
            (start is! int || start <= 0 || start > 253402300799999)) ||
        minute is! int ||
        minute < 0 ||
        minute > 21600) {
      return null;
    }
    return jsonEncode({'startUtcMs': start, 'minute': minute});
  } on FormatException {
    return null;
  }
}

extension SensorStateIdentity on DiscoveredSensor {
  bool sameStoredSensor(DiscoveredSensor? other) =>
      driverId == other?.driverId && storageKey == other?.storageKey;

  String get stateSuffix => _stateSuffix(driverId, storageKey);

  String get historyKey => 'openHealth.history.$stateSuffix';
  String get transferKey => sensorTransferKey(driverId, storageKey);

  String archiveId(DateTime time) {
    final millis = time.toUtc().millisecondsSinceEpoch;
    final identity = driverId == 'aidex' || driverId == 'demo-aidex'
        ? '$driverId|$storageKey|$millis'
        : jsonEncode([driverId, storageKey, millis]);
    return base64Url.encode(utf8.encode(identity)).replaceAll('=', '');
  }
}

/// A deliberately small allowlist. Never archive connection commands, raw
/// setup packets or history resume data as part of the session description.
Map<String, Object?> storedSessionInfo(CgmSessionInfo info) => {
  'sessionStart': ?info.sessionStart?.toUtc().toIso8601String(),
  'warmupMinutes': info.warmupMinutes,
  'expectedLifetimeMinutes': ?info.expectedLifetimeMinutes,
  'sampleIntervalMinutes': ?info.sampleIntervalMinutes,
  'variant': ?info.sensorVariant?.toJson(),
};

CgmSessionInfo? restoreSessionInfo(Object? value) {
  if (value is! Map<String, Object?>) return null;
  final start = value['sessionStart'];
  final warmup = value['warmupMinutes'];
  final lifetime = value['expectedLifetimeMinutes'];
  final cadence = value['sampleIntervalMinutes'];
  final variant = value['variant'];
  return CgmSessionInfo(
    sessionStart: start is String ? DateTime.tryParse(start)?.toLocal() : null,
    warmupMinutes: warmup is int && warmup >= 0 && warmup <= 1440 * 365
        ? warmup
        : const CgmSessionInfo().warmupMinutes,
    expectedLifetimeMinutes: lifetime is int ? lifetime : null,
    sampleIntervalMinutes: cadence is int ? cadence : null,
    sensorVariant: variant is Map<String, Object?>
        ? CgmSensorVariant.fromJson(variant)
        : null,
  );
}
