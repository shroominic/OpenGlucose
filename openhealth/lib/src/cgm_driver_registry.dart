import 'dart:async';
import 'dart:convert';

import 'package:cgm_ble/cgm_ble.dart';
import 'package:cgm_core/cgm_core.dart';

import 'sensor_driver_policy.dart';

typedef CgmDiscoveryMapper = DiscoveredSensor? Function(BleScanResult result);

/// A vendor driver and the pure classifier it uses for shared BLE discovery.
final class CgmDriverRegistration {
  CgmDriverRegistration({
    required this.driver,
    required Iterable<String> scanServiceUuids,
    required this.discover,
    this.policy = const SensorDriverPolicy(),
    this.prepareDiscovery,
    this.requiresUnfilteredScan = false,
  }) : scanServiceUuids = _normalizeServices(scanServiceUuids) {
    if (driver.driverId.trim().isEmpty ||
        driver.driverId.trim() != driver.driverId) {
      throw ArgumentError('A driver needs a non-empty, trimmed ID.');
    }
    if (this.scanServiceUuids.isEmpty && !requiresUnfilteredScan) {
      throw ArgumentError('Filtered discovery needs an advertised service.');
    }
  }

  final CgmDriver driver;
  final SensorDriverPolicy policy;
  final List<String> scanServiceUuids;
  final CgmDiscoveryMapper discover;

  /// Optional read-only restoration before discovery. A failed restoration
  /// or one taking more than a second excludes this driver from the scan.
  final Future<void> Function()? prepareDiscovery;

  /// Some protocols can advertise without a service UUID. Even then, only
  /// results identified by exactly one classifier can reach the UI.
  final bool requiresUnfilteredScan;
}

/// FlutterBluePlus has one process-wide scan. This registry owns that scan
/// and routes both discovered and restored sensors by their stable driver ID.
final class CgmDriverRegistry implements CgmDriver {
  CgmDriverRegistry({
    required BleTransport transport,
    required Iterable<CgmDriverRegistration> registrations,
  }) : _transport = transport {
    for (final registration in registrations) {
      final id = registration.driver.driverId;
      if (_registrations.containsKey(id)) {
        throw ArgumentError('Driver IDs must be unique.');
      }
      _registrations[id] = registration;
    }
    if (_registrations.isEmpty) {
      throw ArgumentError('Register at least one driver.');
    }
    scanServiceUuids = _normalizeServices(
      _registrations.values.expand((entry) => entry.scanServiceUuids),
    );
    usesUnfilteredScan = _registrations.values.any(
      (entry) => entry.requiresUnfilteredScan,
    );
  }

  final BleTransport _transport;
  final _registrations = <String, CgmDriverRegistration>{};
  late final List<String> scanServiceUuids;
  late final bool usesUnfilteredScan;

  Future<void> _lifecycleTail = Future<void>.value();
  _SharedScan? _active;
  Future<void>? _pendingStop;

  @override
  String get driverId => 'openglucose-driver-registry';

  Set<String> get registeredDriverIds => Set.unmodifiable(_registrations.keys);
  bool containsDriver(String driverId) => _registrations.containsKey(driverId);
  CgmDriver? driverFor(String driverId) => _registrations[driverId]?.driver;
  SensorDriverPolicy? policyFor(String driverId) =>
      _registrations[driverId]?.policy;

  @override
  Stream<DiscoveredSensor> scan({
    Duration? timeout,
    bool allowDuplicates = true,
  }) {
    final scan = _SharedScan();
    scan.results.onListen = () {
      if (timeout != null) {
        scan.deadline = Timer(timeout, () => unawaited(_cancel(scan)));
      }
      unawaited(
        _serialize<void>(() async {
          if (scan.results.isClosed) return;
          _retireActiveScan();
          _active = scan;
          // A slow receiver restoration must not hold the lifecycle lock.
          unawaited(_start(scan, timeout, allowDuplicates));
        }).catchError(scan.fail),
      );
    };
    scan.results.onCancel = () {
      if (!scan.results.isClosed) return _cancel(scan);
      return null;
    };
    return scan.results.stream;
  }

  Future<void> _start(
    _SharedScan scan,
    Duration? timeout,
    bool allowDuplicates,
  ) async {
    try {
      final prepared = await Future.wait(_registrations.values.map(_prepare));
      if (scan.results.isClosed || _active != scan) return;
      final available = prepared.whereType<CgmDriverRegistration>().toList();
      if (available.isEmpty) {
        _finish(scan);
        return;
      }
      final unfiltered = available.any((entry) => entry.requiresUnfilteredScan);
      final services = unfiltered
          ? const <String>[]
          : _normalizeServices(
              available.expand((entry) => entry.scanServiceUuids),
            );
      // Adding another vendor must not silently broaden an existing driver's
      // discovery rules. Reapply individual filters only when the shared
      // transport no longer guarantees them. Some platforms omit service
      // details from results even when using an exact hardware filter.
      final filters = <CgmDriverRegistration, Set<String>>{
        for (final entry in available)
          if (!entry.requiresUnfilteredScan &&
              (unfiltered || entry.scanServiceUuids.length < services.length))
            entry: entry.scanServiceUuids.map(_serviceIdentity).toSet(),
      };
      final seen = <(String, String), String>{};
      final source = _transport.scan(
        timeout: timeout,
        allowDuplicates: true,
        withServices: services,
      );
      final subscription = source.listen(
        (result) {
          if (scan.results.isClosed) return;
          final sensor = _identify(result, available, filters);
          if (sensor == null) return;
          if (!allowDuplicates) {
            final key = (sensor.driverId, sensor.deviceId);
            final String signature;
            try {
              signature = jsonEncode(sensor.toJson());
            } on Object {
              // A malformed observation must not break the shared stream.
              return;
            }
            if (seen[key] == signature) return;
            seen[key] = signature;
          }
          scan.results.add(sensor);
        },
        onError: (Object error, StackTrace trace) {
          if (!scan.results.isClosed) scan.results.addError(error, trace);
        },
        onDone: () => _finish(scan),
      );
      // The adapter serializes its global stop/start queue. A replacement
      // scan must reach it even when the old listener's cleanup is stuck.
      // Only a successfully subscribed replacement supersedes that stop.
      scan.cancelSource = subscription.cancel;
      _pendingStop = null;
    } on Object catch (error, trace) {
      scan.fail(error, trace);
      _finish(scan);
    }
  }

  static Future<CgmDriverRegistration?> _prepare(
    CgmDriverRegistration registration,
  ) async {
    try {
      await registration.prepareDiscovery?.call().timeout(
        const Duration(seconds: 1),
      );
      return registration;
    } on Object {
      return null;
    }
  }

  static DiscoveredSensor? _identify(
    BleScanResult result,
    List<CgmDriverRegistration> registrations,
    Map<CgmDriverRegistration, Set<String>> filters,
  ) {
    DiscoveredSensor? match;
    for (final registration in registrations) {
      final filter = filters[registration];
      if (filter != null &&
          !result.serviceUuids.map(_serviceIdentity).any(filter.contains)) {
        continue;
      }
      final DiscoveredSensor? sensor;
      try {
        sensor = registration.discover(result);
      } on Object {
        // A malformed vendor packet must not break every other driver.
        continue;
      }
      if (sensor == null ||
          sensor.driverId != registration.driver.driverId ||
          sensor.deviceId != result.deviceId ||
          sensor.deviceId.trim().isEmpty ||
          sensor.storageKey.trim().isEmpty) {
        continue;
      }
      // Never choose a writable protocol by registration order.
      if (match != null) return null;
      match = sensor;
    }
    return match;
  }

  @override
  Future<CgmSession> connect(DiscoveredSensor sensor) async {
    final driver = driverFor(sensor.driverId);
    if (driver == null ||
        sensor.deviceId.trim().isEmpty ||
        sensor.storageKey.trim().isEmpty) {
      throw ArgumentError(
        'A registered driver and sensor identity are required.',
      );
    }
    return _serialize(() async {
      _retireActiveScan();
      // A direct connection must not race an unconfirmed scanner stop.
      await _pendingStop?.timeout(
        const Duration(seconds: 2),
        onTimeout: () => throw BleFailure(
          kind: BleFailureKind.operationTimedOut,
          operation: BleOperation.scan,
          diagnosticCode: 'registry.scan.stop-timeout',
        ),
      );
      _pendingStop = null;
      final session = await driver.connect(sensor);
      bool matches(DiscoveredSensor actual) =>
          actual.driverId == sensor.driverId &&
          actual.storageKey == sensor.storageKey &&
          actual.deviceId == sensor.deviceId;
      if (!matches(session.sensor) ||
          !matches(session.currentSnapshot.sensor)) {
        await session.disconnect();
        throw StateError('The driver returned a different sensor.');
      }
      return session;
    });
  }

  void _finish(_SharedScan scan) {
    if (_active == scan) _active = null;
    scan.close();
  }

  Future<void> _cancel(_SharedScan scan) {
    scan.close();
    return _serialize<void>(() async {
      if (_active == scan) _retireActiveScan();
    });
  }

  void _retireActiveScan() {
    final scan = _active;
    if (scan == null) return;
    _finish(scan);
    final cancel = scan.cancelSource;
    if (cancel == null) return;
    final stop = _pendingStop = Future<void>.sync(cancel);
    // Cancellation on a source error must not surface a second error to
    // StreamIterator. Keep the original outcome for any direct connection.
    stop.ignore();
  }

  Future<T> _serialize<T>(Future<T> Function() action) {
    final result = _lifecycleTail.then((_) => action());
    _lifecycleTail = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return result;
  }
}

final class _SharedScan {
  final results = StreamController<DiscoveredSensor>();
  Future<void> Function()? cancelSource;
  Timer? deadline;

  void fail(Object error, StackTrace trace) {
    if (!results.isClosed) results.addError(error, trace);
    close();
  }

  void close() {
    deadline?.cancel();
    // A paused UI listener must never hold up the next BLE operation.
    if (!results.isClosed) unawaited(results.close());
  }
}

List<String> _normalizeServices(Iterable<String> services) {
  final seen = <String>{};
  return List.unmodifiable(
    services
        .map((value) => value.trim())
        .where(
          (value) => value.isNotEmpty && seen.add(_serviceIdentity(value)),
        ),
  );
}

String _serviceIdentity(String value) {
  final id = value.trim().toLowerCase();
  if (id.length == 36 &&
      id.startsWith('0000') &&
      id.endsWith('-0000-1000-8000-00805f9b34fb')) {
    return id.substring(4, 8);
  }
  return id;
}
