import 'dart:async';
import 'dart:convert';

import 'package:cgm_ble/cgm_ble.dart';
import 'package:cgm_core/cgm_core.dart';
import 'package:cgm_discovery/cgm_discovery.dart';

import 'sensor_driver_policy.dart';

typedef CgmDiscoveryMapper = DiscoveredSensor? Function(BleScanResult result);

enum BetaCheckResult {
  cancelled,
  unavailable,
  matched,
  mismatch,
  failed,
  sibionicsGs1(BetaSensorModel.sibionicsGs1),
  sibionicsGs3(BetaSensorModel.sibionicsGs3),
  anytime5p(BetaSensorModel.anytime5p),
  anytime5pV1140(BetaSensorModel.anytime5pV1140),
  anytime5pV1150(BetaSensorModel.anytime5pV1150)
  ;

  const BetaCheckResult([this._model]);
  final BetaSensorModel? _model;

  /// Fixed public label. No raw Bluetooth attribute reaches the UI.
  String? get modelLabel => _model?.label;

  static BetaCheckResult _reported(BetaSensorModel? model) => model == null
      ? matched
      : values.singleWhere((result) => result._model == model);
}

/// A vendor driver and the pure classifier it uses for shared BLE discovery.
final class CgmDriverRegistration {
  CgmDriverRegistration({
    required this.driver,
    required Iterable<String> scanServiceUuids,
    required this.discover,
    this.discoverWithoutServices,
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

  /// Optional independent evidence when the advertised list lacks this
  /// driver's UUID, e.g. a corresponding service-data key on the same packet.
  final CgmDiscoveryMapper? discoverWithoutServices;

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
    Iterable<BetaSensorFamily> betaFamilies = const [],
  }) : _transport = transport {
    for (final family in betaFamilies) {
      _betaFamilies[family.driverId] = family;
    }
    for (final registration in registrations) {
      final id = registration.driver.driverId;
      if (_registrations.containsKey(id) || _betaFamilies.containsKey(id)) {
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
    usesUnfilteredScan =
        _betaFamilies.isNotEmpty ||
        _registrations.values.any(
          (entry) => entry.requiresUnfilteredScan,
        );
  }

  final BleTransport _transport;
  final _registrations = <String, CgmDriverRegistration>{};
  // Candidates deliberately have no session driver, restore policy or commands.
  final _betaFamilies = <String, BetaSensorFamily>{};
  final _candidates = <String, DiscoveredSensor>{};
  final _conflicts = <String>{};
  final _observations = <String, String>{};
  final _advertisedSerials = <String, String>{};
  final _unavailable = <String>{};
  final _local = <String, BleLocalConnection>{};
  int _lookupNumber = 0;
  final _pendingCleanup = <String>{};
  final _scanAge = Stopwatch();
  int _scanNumber = 0;
  bool _checking = false;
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
  BetaSensorFamily? betaFamilyFor(String driverId) => _betaFamilies[driverId];

  @override
  Stream<DiscoveredSensor> scan({
    Duration? timeout,
    bool allowDuplicates = true,
    void Function(String deviceId)? onConflict,
  }) {
    final scan = _SharedScan(onConflict);
    scan.results.onListen = () {
      scan.number = ++_scanNumber;
      _candidates.clear();
      _conflicts.clear();
      _observations.clear();
      _advertisedSerials.clear();
      _unavailable.clear();
      _local.clear();
      _scanAge
        ..reset()
        ..start();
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
      if (scan.results.isClosed ||
          _active != scan ||
          scan.number != _scanNumber) {
        return;
      }
      final available = prepared.whereType<CgmDriverRegistration>().toList();
      if (available.isEmpty && _betaFamilies.isEmpty) {
        _finish(scan);
        return;
      }
      final unfiltered =
          _betaFamilies.isNotEmpty ||
          available.any((entry) => entry.requiresUnfilteredScan);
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
      final seen = <(String, String), (String, bool?)>{};
      final source = _transport.scan(
        timeout: timeout,
        allowDuplicates: true,
        withServices: services,
      );
      final subscription = source.listen(
        (result) {
          if (scan.results.isClosed || scan.number != _scanNumber) return;
          final sensor = _identify(result, available, filters);
          if (sensor == null) return;
          if (!allowDuplicates) {
            final key = (sensor.driverId, sensor.deviceId);
            final (String, bool?) signature;
            try {
              signature = (jsonEncode(sensor.toJson()), result.connectable);
            } on Object {
              // A malformed observation must not break the shared stream.
              return;
            }
            if (seen[key] == signature) return;
            seen[key] = signature;
          }
          if (_betaFamilies.containsKey(sensor.driverId)) {
            if (scan.failed) return;
            _candidates[sensor.deviceId] = sensor;
          }
          scan.results.add(sensor);
        },
        onError: (Object error, StackTrace trace) {
          if (scan.results.isClosed || scan.number != _scanNumber) return;
          scan.failed = true;
          _candidates.clear();
          scan.results.addError(error, trace);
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

  DiscoveredSensor? _identify(
    BleScanResult result,
    List<CgmDriverRegistration> registrations,
    Map<CgmDriverRegistration, Set<String>> filters,
  ) {
    final id = result.deviceId;
    if (_conflicts.contains(id)) return null;
    DiscoveredSensor? match;
    for (final family in _betaFamilies.values) {
      final candidate = family.discover(result);
      if (candidate == null) continue;
      if (match != null) return _discardConflict(id);
      match = candidate;
    }
    for (final registration in registrations) {
      final filter = filters[registration];
      var discover = registration.discover;
      if (filter != null &&
          !result.serviceUuids.map(_serviceIdentity).any(filter.contains)) {
        final fallback = registration.discoverWithoutServices;
        if (fallback == null) continue;
        discover = fallback;
      }
      final DiscoveredSensor? sensor;
      try {
        sensor = discover(result);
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
      if (match != null) return _discardConflict(id);
      match = sensor;
    }
    if (match != null) {
      final previous = _observations[id];
      if (_betaFamilies.isNotEmpty &&
          previous != null &&
          previous != match.driverId) {
        return _discardConflict(id);
      }
      _observations[id] = match.driverId;
      // Repeat packets can omit the name. Keep the previous evidence so
      // two different serials cannot be hidden by an intervening blank.
      final serial = match.metadata['serial']?.trim().toUpperCase();
      if (serial != null &&
          serial.isNotEmpty &&
          _advertisedSerials.putIfAbsent(id, () => serial) != serial) {
        return _discardConflict(id);
      }
    }
    // A later packet may omit the name. Keep only the latest radio hint for
    // exact scan identities. It cannot authorize a match or erase a conflict.
    if (_observations.containsKey(id) && result.connectable == false) {
      _unavailable.add(id);
    } else {
      _unavailable.remove(id);
    }
    return match;
  }

  DiscoveredSensor? _discardConflict(String id) {
    _candidates.remove(id);
    _unavailable.remove(id);
    _local.remove(id);
    if (_conflicts.add(id) && _observations.containsKey(id)) {
      _active?.onConflict?.call(id);
    }
    return null;
  }

  bool hasConflictingEvidence(String deviceId) => _conflicts.contains(deviceId);

  bool isUnavailable(String deviceId) => _unavailable.contains(deviceId);
  bool isPairedHere(String deviceId) =>
      _local[deviceId] == BleLocalConnection.paired;
  bool isConnectedHere(String deviceId) =>
      _local[deviceId] == BleLocalConnection.connected;

  /// Optional display evidence only. Never persist it in the selected sensor
  /// or use a saved bond as a substitute for a fresh advertisement.
  Future<void> refreshLocalConnections() async {
    final scan = _scanNumber;
    final lookup = ++_lookupNumber;
    _local.clear();
    final transport = _transport;
    if (transport is! BleLocalConnectionLookup || !scanIsRecent) return;
    final ids = Set<String>.unmodifiable(
      _observations.keys.where((id) => !_conflicts.contains(id)),
    );
    if (ids.isEmpty) return;
    try {
      final hints = await transport
          .localConnections(deviceIds: ids, withServices: scanServiceUuids)
          .timeout(const Duration(seconds: 1));
      if (scan != _scanNumber || lookup != _lookupNumber || !scanIsRecent) {
        return;
      }
      for (final id in ids) {
        final hint = hints[id];
        if (hint != null && !_conflicts.contains(id)) _local[id] = hint;
      }
    } on Object {
      // The scan remains usable when the system cannot provide this information.
    }
  }

  int get scanNumber => _scanNumber;
  bool get hasConflicts => _conflicts.isNotEmpty;
  bool suffixSeenElsewhere(String deviceId, String suffix) =>
      _advertisedSerials.entries.any(
        (entry) => entry.key != deviceId && entry.value.endsWith(suffix),
      );
  bool get scanIsRecent => _scanAge.elapsed < const Duration(minutes: 1);

  bool permitsSession(String deviceId) =>
      !_checking &&
      !_pendingCleanup.contains(deviceId) &&
      (_scanAge.elapsed >= const Duration(minutes: 1) ||
          (!_conflicts.contains(deviceId) &&
              !_candidates.containsKey(deviceId)));

  /// Confirmation is per attempt and cannot be restored from sensor metadata.
  /// Keep the dialog outside the BLE queue. Check the same scan again after
  /// confirmation and after scanner teardown, including any newer packets.
  Future<BetaCheckResult> checkBetaSensor(
    DiscoveredSensor sensor, {
    required Future<bool> Function() confirm,
    required bool Function() stillCurrent,
  }) async {
    final family = betaFamilyFor(sensor.driverId);
    final id = sensor.deviceId;
    final number = _scanNumber;
    bool valid() =>
        number == _scanNumber &&
        _scanAge.elapsed < const Duration(minutes: 1) &&
        _candidates[id]?.driverId == sensor.driverId &&
        !isUnavailable(id) &&
        !_candidates.values.any(
          (other) =>
              other.deviceId != id &&
              other.driverId == sensor.driverId &&
              !isUnavailable(other.deviceId),
        ) &&
        stillCurrent();
    if (family == null ||
        !family.canCheck ||
        _checking ||
        _pendingCleanup.contains(id) ||
        !identical(sensor, _candidates[id]) ||
        !valid()) {
      return BetaCheckResult.unavailable;
    }
    _checking = true;
    try {
      if (!await confirm()) return BetaCheckResult.cancelled;
      if (!valid()) return BetaCheckResult.unavailable;
      final result = await _serialize(() async {
        if (!valid()) return BetaCheckResult.unavailable;
        await _stopForConnection();
        if (!valid()) return BetaCheckResult.unavailable;
        final pending = _transport.connect(id);
        final connection = await pending.timeout(
          const Duration(seconds: 15),
          onTimeout: () {
            // Future.timeout cannot cancel native work. Close a late link too.
            _trackCleanup(
              id,
              pending.then((lateLink) => lateLink.disconnect()),
            );
            throw TimeoutException('Bluetooth connection timed out');
          },
        );
        try {
          if (connection.deviceId != id || !valid()) {
            return BetaCheckResult.unavailable;
          }
          final services = await connection.discoverServices().timeout(
            const Duration(seconds: 12),
          );
          bool current() => connection.deviceId == id && valid();
          if (!current()) return BetaCheckResult.unavailable;
          if (!family.matchesServices(services)) {
            return BetaCheckResult.mismatch;
          }
          final plan = family.deviceInformation(services);
          if (plan == null) return BetaCheckResult.matched;

          // Device Information is optional. An unreadable attribute must not
          // erase the service match or authorize more reads on this link.
          Future<List<int>?> read(BleCharacteristicRef ref) async {
            try {
              return await connection
                  .read(ref)
                  .timeout(
                    const Duration(seconds: 3),
                  );
            } on Object {
              return null;
            }
          }

          final model = await read(plan.model);
          if (!current()) return BetaCheckResult.unavailable;
          if (model == null) return BetaCheckResult.matched;
          final maker = plan.manufacturer;
          final manufacturer = maker == null ? null : await read(maker);
          if (!current()) return BetaCheckResult.unavailable;
          if (maker != null && manufacturer == null) {
            return BetaCheckResult.matched;
          }
          final reported = plan.classify(
            modelBytes: model,
            manufacturerBytes: manufacturer,
          );
          final firmware = plan.firmware;
          if (reported != BetaSensorModel.anytime5p || firmware == null) {
            return BetaCheckResult._reported(reported);
          }
          final revision = await read(firmware);
          if (!current()) return BetaCheckResult.unavailable;
          return BetaCheckResult._reported(
            plan.classify(
              modelBytes: model,
              manufacturerBytes: manufacturer,
              firmwareBytes: revision,
            ),
          );
        } finally {
          final closing = connection.disconnect();
          await closing.timeout(
            const Duration(seconds: 5),
            onTimeout: () {
              _trackCleanup(id, closing);
              throw TimeoutException('Bluetooth disconnect timed out');
            },
          );
        }
      });
      // Disconnect can take several seconds. Do not publish a result to a
      // different scan if the user left this one during cleanup.
      return valid() ? result : BetaCheckResult.unavailable;
    } on Object {
      return BetaCheckResult.failed;
    } finally {
      _checking = false;
    }
  }

  void _trackCleanup(String id, Future<void> cleanup) {
    // A late disconnect operates on the peripheral, so retrying this ID
    // before cleanup settles could tear down a newer connection.
    _pendingCleanup.add(id);
    cleanup.whenComplete(() => _pendingCleanup.remove(id)).ignore();
  }

  Future<void> _stopForConnection() async {
    _retireActiveScan();
    await _pendingStop?.timeout(
      const Duration(seconds: 2),
      onTimeout: () => throw BleFailure(
        kind: BleFailureKind.operationTimedOut,
        operation: BleOperation.scan,
        diagnosticCode: 'registry.scan.stop-timeout',
      ),
    );
    _pendingStop = null;
  }

  @override
  Future<CgmSession> connect(DiscoveredSensor sensor) async {
    final driver = driverFor(sensor.driverId);
    if (driver == null ||
        !permitsSession(sensor.deviceId) ||
        sensor.deviceId.trim().isEmpty ||
        sensor.storageKey.trim().isEmpty) {
      throw ArgumentError(
        'A registered driver and sensor identity are required.',
      );
    }
    return _serialize(() async {
      await _stopForConnection();
      if (!permitsSession(sensor.deviceId)) {
        throw StateError('The scan did not identify a unique sensor.');
      }
      _candidates.clear();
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
  _SharedScan(this.onConflict);
  final void Function(String deviceId)? onConflict;
  late final int number;
  bool failed = false;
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
  if (id.length == 8 && id.startsWith('0000')) return id.substring(4);
  if (id.length == 36 &&
      id.startsWith('0000') &&
      id.endsWith('-0000-1000-8000-00805f9b34fb')) {
    return id.substring(4, 8);
  }
  return id;
}
