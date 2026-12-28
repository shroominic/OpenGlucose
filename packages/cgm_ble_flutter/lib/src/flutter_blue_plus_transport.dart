import 'dart:async';
import 'dart:io';

import 'package:cgm_ble/cgm_ble.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart' as fbp;

import 'macos_peripheral_lookup.dart';
import 'scan_cleanup.dart';
import 'scan_hints.dart';

class FlutterBluePlusTransport implements BleLocalConnectionLookup {
  const FlutterBluePlusTransport({
    this.androidUsesFineLocation = true,
    this.androidCheckLocationServices = true,
    this.adapterReadyTimeout = const Duration(seconds: 10),
    this.operationTimeout = const Duration(seconds: 12),
    this.discoveryTimeout = const Duration(seconds: 30),
    this.showPowerAlert = true,
    this.restoreState = false,
  });

  final bool androidUsesFineLocation;
  final bool androidCheckLocationServices;
  final Duration adapterReadyTimeout;
  final Duration operationTimeout;
  final Duration discoveryTimeout;
  final bool showPowerAlert;
  final bool restoreState;

  static Future<void>? _setOptionsFuture;
  static final _macosLookup = MacosPeripheralLookup();
  // FlutterBluePlus has one scanner, even across transport instances.
  static void Function()? _cancelDiscovery;
  static Future<void>? _pendingStop;

  static Future<void> _stopScan() async {
    // The plugin serializes stop with start. Queue this stop immediately,
    // even when start has not returned, before a replacement can take over.
    final stop = fbp.FlutterBluePlus.stopScan();
    _pendingStop = stop;
    try {
      await stop;
    } catch (error, stackTrace) {
      Error.throwWithStackTrace(
        classifyFlutterBluePlusFailure(error, operation: BleOperation.scan),
        stackTrace,
      );
    } finally {
      if (identical(_pendingStop, stop)) _pendingStop = null;
    }
  }

  @override
  Stream<BleScanResult> scan({
    Duration? timeout,
    bool allowDuplicates = true,
    List<String>? withServices,
  }) {
    _cancelDiscovery?.call();
    final controller = StreamController<BleScanResult>();
    // Classify results against the same filter snapshot sent to the radio.
    final services = List<String>.unmodifiable(withServices ?? const []);
    final seen = <String, String>{};
    final isMac = !kIsWeb && Platform.isMacOS;
    final owner = Object();
    final lookupFinished = isMac ? _macosLookup.beginDiscovery(owner) : null;

    StreamSubscription<List<fbp.ScanResult>>? resultsSubscription;
    StreamSubscription<bool>? scanningSubscription;
    Timer? deadline;
    var startRequested = false;
    var startedScan = false;
    var closed = false;

    Future<void> closeStream({bool stopScan = true}) async {
      if (closed) return;
      closed = true;
      deadline?.cancel();
      _cancelDiscovery = null;
      // Completion of the caller's stream must never wait for plugin work.
      unawaited(controller.close());
      final ownsScan = !isMac || _macosLookup.ownsDiscovery(owner);
      if (isMac) _macosLookup.endDiscovery(owner);
      try {
        await releaseScanResources(
          stop: stopScan && startRequested && ownsScan ? _stopScan : null,
          cancelResults: resultsSubscription?.cancel,
          cancelScanning: scanningSubscription?.cancel,
        );
      } on TimeoutException {
        // The stop was queued. A subsequent discovery still waits for it,
        // but a wedged native scanner cannot block subscription.cancel().
        return;
      } catch (error, stackTrace) {
        Error.throwWithStackTrace(
          classifyFlutterBluePlusFailure(error, operation: BleOperation.scan),
          stackTrace,
        );
      }
    }

    void finish() => closeStream().ignore();

    void fail(Object error, StackTrace stackTrace) {
      if (closed) return;
      controller.addError(
        classifyFlutterBluePlusFailure(error, operation: BleOperation.scan),
        stackTrace,
      );
      finish();
    }

    String signatureOf(BleScanResult result) {
      final manufacturer = result.manufacturerData
          .map((entry) => '${entry.companyId}:${entry.bytes.join(",")}')
          .join('|');
      final signature =
          '${result.rssi}|${result.connectable}|$manufacturer|${result.serviceUuids.join('|')}';
      if (services.isNotEmpty) return signature;
      // A scan response can supply identity evidence missing in the first packet.
      return '$signature|${result.serviceData.keys.join(',')}|${result.deviceName}';
    }

    void emitScanResult(fbp.ScanResult value) {
      if (closed) return;
      final mapped = _mapScanResult(
        value,
        serviceFiltered: services.isNotEmpty,
      );
      if (isMac) _macosLookup.observedAdvertisement(mapped.deviceId);
      if (!allowDuplicates) {
        final signature = signatureOf(mapped);
        if (seen[mapped.deviceId] == signature) {
          return;
        }
        seen[mapped.deviceId] = signature;
      }
      if (!controller.isClosed) {
        controller.add(mapped);
      }
    }

    controller.onCancel = closeStream;
    _cancelDiscovery = finish;
    if (timeout != null) deadline = Timer(timeout, finish);

    unawaited(() async {
      try {
        if (lookupFinished != null) await lookupFinished;
        // onScanResults replays the last result if a previous radio scan
        // is still active. Never attribute that result to this new window.
        final stop = _pendingStop;
        if (stop != null) await stop.timeout(operationTimeout);
        if (closed) return;
        await _ensureAdapterReady();
        if (closed || (isMac && !_macosLookup.ownsDiscovery(owner))) {
          closeStream(stopScan: false).ignore();
          return;
        }
        resultsSubscription = fbp.FlutterBluePlus.onScanResults.listen((
          results,
        ) {
          for (final result in results) {
            emitScanResult(result);
          }
        }, onError: fail);
        scanningSubscription = fbp.FlutterBluePlus.isScanning.listen((
          scanning,
        ) {
          if (startedScan && !scanning) {
            closeStream(stopScan: false).ignore();
          }
        }, onError: fail);
        // Our timer covers startup too. A second plugin timer could enqueue
        // a duplicate stop after ownership has passed to the next scan.
        startRequested = true;
        await fbp.FlutterBluePlus.startScan(
          withServices: services.map(fbp.Guid.new).toList(growable: false),
          continuousUpdates: true,
          oneByOne: true,
          androidUsesFineLocation: androidUsesFineLocation,
          androidCheckLocationServices: androidCheckLocationServices,
        );
        startedScan = true;
        if (!fbp.FlutterBluePlus.isScanningNow) {
          closeStream(stopScan: false).ignore();
        }
      } catch (error, stackTrace) {
        fail(error, stackTrace);
      }
    }());

    return controller.stream;
  }

  @override
  Future<Map<String, BleLocalConnection>> localConnections({
    required Set<String> deviceIds,
    required List<String> withServices,
  }) async {
    // Do not initialize the radio, present a power alert or request permission.
    if (kIsWeb ||
        fbp.FlutterBluePlus.adapterStateNow != fbp.BluetoothAdapterState.on) {
      return const {};
    }
    return lookupScanHints(
      platform: Platform.operatingSystem,
      deviceIds: deviceIds,
      withServices: withServices,
      bonded: () => fbp.FlutterBluePlus.bondedDevices,
      connected: fbp.FlutterBluePlus.systemDevices,
    );
  }

  @override
  Future<BleConnection> connect(
    String deviceId, {
    Duration timeout = const Duration(seconds: 10),
  }) async {
    try {
      final isMac = !kIsWeb && Platform.isMacOS;
      if (!isMac) _cancelDiscovery?.call();
      // A late native start/stop can hold the plugin's method queue. Never
      // enqueue a GATT connection that might outlive the caller's attempt.
      final stop = _pendingStop;
      if (stop != null) await stop.timeout(operationTimeout);
      await _ensureAdapterReady();
      // CoreBluetooth returns uppercase UUIDs. The Darwin plugin compares its
      // UUIDString to the supplied remote ID with a case-sensitive comparison.
      final device = fbp.BluetoothDevice.fromId(
        isMac ? deviceId.toUpperCase() : deviceId,
      );
      Future<void> directConnect() => device.connect(
        // Keep compatibility with the app's locked flutter_blue_plus 2.2.x.
        // ignore: deprecated_member_use
        license: fbp.License.free,
        timeout: timeout,
        mtu: null,
      );
      if (isMac) {
        await _macosLookup.connect(
          deviceId: device.remoteId.str,
          timeout: timeout,
          directConnect: directConnect,
          isScanning: () => fbp.FlutterBluePlus.isScanningNow,
          advertisements: () => fbp.FlutterBluePlus.onScanResults.expand(
            (batch) => batch.map((result) => result.device.remoteId.str),
          ),
          startScan: (id) => fbp.FlutterBluePlus.startScan(
            withRemoteIds: [id],
            oneByOne: true,
          ),
          stopScan: _stopScan,
        );
      } else {
        await connectWithScanStoppedRetry<void>(
          stopScan: () => _stopScan().timeout(operationTimeout),
          connect: directConnect,
          shouldRetry: _shouldRetryAndroidConnect,
          waitBeforeRetry: () =>
              Future<void>.delayed(const Duration(milliseconds: 800)),
        );
      }
      return _FlutterBluePlusConnection(
        device,
        operationTimeout: operationTimeout,
        discoveryTimeout: discoveryTimeout,
      );
    } catch (error, stackTrace) {
      Error.throwWithStackTrace(
        classifyFlutterBluePlusFailure(error, operation: BleOperation.connect),
        stackTrace,
      );
    }
  }

  Future<void> _ensureAdapterReady() async {
    try {
      await _ensureConfigured();
      final state = await fbp.FlutterBluePlus.adapterState
          .where(
            (value) =>
                value != fbp.BluetoothAdapterState.unknown &&
                value != fbp.BluetoothAdapterState.turningOn,
          )
          .first
          .timeout(adapterReadyTimeout);
      switch (state) {
        case fbp.BluetoothAdapterState.on:
          return;
        case fbp.BluetoothAdapterState.unauthorized:
          throw BleFailure(
            kind: BleFailureKind.permissionRequired,
            operation: BleOperation.adapter,
            diagnosticCode: 'fbp.adapter.unauthorized',
          );
        case fbp.BluetoothAdapterState.off ||
            fbp.BluetoothAdapterState.turningOff:
          throw BleFailure(
            kind: BleFailureKind.bluetoothOff,
            operation: BleOperation.adapter,
            diagnosticCode: 'fbp.adapter.off',
          );
        case fbp.BluetoothAdapterState.unavailable:
          throw BleFailure(
            kind: BleFailureKind.bluetoothUnavailable,
            operation: BleOperation.adapter,
            diagnosticCode: 'fbp.adapter.unavailable',
          );
        case fbp.BluetoothAdapterState.unknown ||
            fbp.BluetoothAdapterState.turningOn:
          throw BleFailure(
            kind: BleFailureKind.bluetoothUnavailable,
            operation: BleOperation.adapter,
            diagnosticCode: 'fbp.adapter.not-ready',
          );
      }
    } catch (error, stackTrace) {
      Error.throwWithStackTrace(
        classifyFlutterBluePlusFailure(error, operation: BleOperation.adapter),
        stackTrace,
      );
    }
  }

  Future<void> _ensureConfigured() async {
    if (kIsWeb) {
      return;
    }
    if (!Platform.isIOS && !Platform.isMacOS) {
      return;
    }
    _setOptionsFuture ??= fbp.FlutterBluePlus.setOptions(
      showPowerAlert: showPowerAlert,
      restoreState: restoreState,
    );
    await _setOptionsFuture;
  }

  BleScanResult _mapScanResult(
    fbp.ScanResult result, {
    required bool serviceFiltered,
  }) {
    final advertisement = result.advertisementData;
    // Broad scans can identify candidate families by an exact local name.
    // Neither a cached OS name nor a trimmed near-match is fresh evidence.
    var name = advertisement.advName;
    if (serviceFiltered) {
      name = name.trim();
      if (name.isEmpty) name = result.device.platformName.trim();
    }
    return BleScanResult(
      deviceId: result.device.remoteId.str,
      deviceName: name,
      rssi: result.rssi,
      connectable: advertisedConnectability(
        advertisement.connectable,
        android: Platform.isAndroid,
      ),
      serviceUuids: advertisement.serviceUuids
          .map((uuid) => _normalizeUuid(uuid.toString()))
          .toList(growable: false),
      manufacturerData: advertisement.manufacturerData.entries
          .map(
            (entry) => BleManufacturerData(
              companyId: entry.key,
              bytes: List<int>.from(entry.value, growable: false),
            ),
          )
          .toList(growable: false),
      serviceData: <String, List<int>>{
        for (final entry in advertisement.serviceData.entries)
          _normalizeUuid(entry.key.toString()): List<int>.from(
            entry.value,
            growable: false,
          ),
      },
    );
  }

  bool _shouldRetryAndroidConnect(Object error) {
    if (kIsWeb || !Platform.isAndroid) {
      return false;
    }
    final message = error.toString().toUpperCase();
    return message.contains('ANDROID_SPECIFIC_ERROR') ||
        message.contains('CONNECT') && message.contains('133');
  }
}

/// Runs both the initial connection attempt and its optional retry only after
/// FlutterBluePlus has finished stopping its scanner.
///
/// Some Android Bluetooth stacks cannot establish GATT while a BLE scan is
/// active. Calling [stopScan] unconditionally also serializes against a scan
/// that is still starting inside FlutterBluePlus.
@visibleForTesting
Future<T> connectWithScanStoppedRetry<T>({
  required Future<void> Function() stopScan,
  required Future<T> Function() connect,
  required bool Function(Object error) shouldRetry,
  required Future<void> Function() waitBeforeRetry,
}) async {
  Future<T> attempt() async {
    await stopScan();
    return connect();
  }

  try {
    return await attempt();
  } catch (error, stackTrace) {
    if (!shouldRetry(error)) {
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  await waitBeforeRetry();
  return attempt();
}

/// Discovers the GATT table without subscribing to the optional Service
/// Changed characteristic.
///
/// OpenGlucose does not consume FlutterBluePlus' service-reset stream, and the
/// extra protected subscription can fail on stricter Android BLE stacks.
@visibleForTesting
Future<T> discoverServicesWithoutServiceChanged<T>(
  Future<T> Function(bool subscribeToServicesChanged, int timeoutSeconds)
  discoverServices, {
  required Duration timeout,
}) {
  return discoverServices(false, _flutterBluePlusTimeoutSeconds(timeout));
}

/// Runs a notification subscription with FlutterBluePlus owning its timeout.
///
/// The plugin serializes BLE operations behind a global mutex. Returning its
/// Future directly ensures the mutex is released before setup recovery starts.
@visibleForTesting
Future<T> setNotifyWithPluginTimeout<T>(
  Future<T> Function(int timeoutSeconds) setNotifyValue, {
  required Duration timeout,
}) {
  return setNotifyValue(_flutterBluePlusTimeoutSeconds(timeout));
}

/// Runs a characteristic write with FlutterBluePlus owning its timeout.
///
/// In with-response mode, the returned plugin Future completes only after the
/// ATT Write Response. Returning that Future directly prevents a late,
/// irreversible write from completing after an outer Dart timeout fires.
@visibleForTesting
Future<T> writeWithPluginTimeout<T>(
  Future<T> Function(bool withoutResponse, int timeoutSeconds) write, {
  required bool withoutResponse,
  required Duration timeout,
}) {
  return write(withoutResponse, _flutterBluePlusTimeoutSeconds(timeout));
}

/// Runs a bond removal with FlutterBluePlus owning its operation timeout.
@visibleForTesting
Future<T> removeBondWithPluginTimeout<T>(
  Future<T> Function(int timeoutSeconds) removeBond, {
  required Duration timeout,
}) {
  return removeBond(_flutterBluePlusTimeoutSeconds(timeout));
}

/// Runs a disconnect with FlutterBluePlus owning its operation timeout.
@visibleForTesting
Future<T> disconnectWithPluginTimeout<T>(
  Future<T> Function(int timeoutSeconds) disconnect, {
  required Duration timeout,
}) {
  return disconnect(_flutterBluePlusTimeoutSeconds(timeout));
}

class _FlutterBluePlusConnection implements BleSensorBondRelease {
  _FlutterBluePlusConnection(
    this._device, {
    required this.operationTimeout,
    required this.discoveryTimeout,
  });

  final fbp.BluetoothDevice _device;
  final Duration operationTimeout;
  final Duration discoveryTimeout;
  final Map<String, fbp.BluetoothCharacteristic> _characteristics =
      <String, fbp.BluetoothCharacteristic>{};

  @override
  String get deviceId => _device.remoteId.str;

  @override
  bool get supportsBondLifecycle => !kIsWeb && Platform.isAndroid;

  @override
  bool get supportsSensorBondRelease =>
      !kIsWeb && (Platform.isIOS || Platform.isMacOS);

  @override
  Stream<BleConnectionState> get connectionStates => _device.connectionState
      .map(
        (state) => switch (state) {
          fbp.BluetoothConnectionState.connected =>
            BleConnectionState.connected,
          _ => BleConnectionState.disconnected,
        },
      )
      .transform(
        StreamTransformer<BleConnectionState, BleConnectionState>.fromHandlers(
          handleError: (error, stackTrace, sink) {
            sink.addError(
              classifyFlutterBluePlusFailure(
                error,
                operation: BleOperation.connect,
              ),
              stackTrace,
            );
          },
        ),
      );

  @override
  Future<void> ensureBonded() async {
    await _runBleOperation<void>(BleOperation.bond, () async {
      if (kIsWeb || !Platform.isAndroid) {
        return;
      }
      await ensureAndroidBond(
        currentState: currentBondState,
        bondStates: _device.bondState.map(
          (state) => (
            state: _mapBondState(state),
            previousState: _mapOptionalBondState(_device.prevBondState),
          ),
        ),
        createBond: () => _device.createBond(),
        reconciliationTimeout: const Duration(seconds: 90),
      );
    });
  }

  @override
  Future<BleBondState> currentBondState() async {
    return _runBleOperation<BleBondState>(BleOperation.bond, () async {
      if (kIsWeb || !Platform.isAndroid) {
        return BleBondState.unknown;
      }
      final bondState = await _device.bondState.first.timeout(operationTimeout);
      return _mapBondState(bondState);
    });
  }

  @override
  Future<void> requestMtu(int mtu) async {
    await _runBleOperation<void>(BleOperation.requestMtu, () async {
      if (kIsWeb || !Platform.isAndroid) {
        return;
      }
      await _device.requestMtu(mtu).timeout(operationTimeout);
    });
  }

  @override
  Future<List<BleService>> discoverServices() async {
    return _runBleOperation<List<BleService>>(
      BleOperation.discoverServices,
      () async {
        final services = await discoverServicesWithoutServiceChanged(
          (subscribeToServicesChanged, timeoutSeconds) =>
              _device.discoverServices(
                subscribeToServicesChanged: subscribeToServicesChanged,
                timeout: timeoutSeconds,
              ),
          timeout: discoveryTimeout,
        );
        _cacheServices(services);
        return services
            .where(
              (service) =>
                  service.isPrimary && service.remoteId == _device.remoteId,
            )
            .map(
              (service) => BleService(
                uuid: _normalizeUuid(service.uuid.toString()),
                characteristics: service.characteristics
                    .where((ref) => _belongsToService(service, ref))
                    .map(
                      (characteristic) => BleCharacteristicRef(
                        serviceUuid: _normalizeUuid(service.uuid.toString()),
                        characteristicUuid: _normalizeUuid(
                          characteristic.uuid.toString(),
                        ),
                        properties: BleCharacteristicProperties(
                          read: characteristic.properties.read,
                          write: characteristic.properties.write,
                          writeWithoutResponse:
                              characteristic.properties.writeWithoutResponse,
                          notify: characteristic.properties.notify,
                          indicate: characteristic.properties.indicate,
                        ),
                      ),
                    )
                    .toList(growable: false),
              ),
            )
            .toList(growable: false);
      },
    );
  }

  @override
  Future<List<int>> read(BleCharacteristicRef characteristic) async {
    return _runBleOperation<List<int>>(BleOperation.read, () async {
      final resolved = await _resolveCharacteristic(characteristic);
      return resolved.read(
        timeout: _flutterBluePlusTimeoutSeconds(operationTimeout),
      );
    });
  }

  @override
  Future<void> write(
    BleCharacteristicRef characteristic,
    List<int> value, {
    bool withoutResponse = false,
  }) async {
    await _runBleOperation<void>(BleOperation.write, () async {
      final resolved = await _resolveCharacteristic(characteristic);
      await writeWithPluginTimeout<void>(
        (writeWithoutResponse, timeoutSeconds) => resolved.write(
          value,
          withoutResponse: writeWithoutResponse,
          timeout: timeoutSeconds,
        ),
        withoutResponse: withoutResponse,
        timeout: operationTimeout,
      );
    });
  }

  @override
  Future<void> setNotify(
    BleCharacteristicRef characteristic,
    bool enabled,
  ) async {
    await _runBleOperation<void>(BleOperation.subscribe, () async {
      final resolved = await _resolveCharacteristic(characteristic);
      await setNotifyWithPluginTimeout<void>((timeoutSeconds) async {
        await resolved.setNotifyValue(enabled, timeout: timeoutSeconds);
      }, timeout: operationTimeout);
    });
  }

  @override
  Stream<List<int>> notifications(BleCharacteristicRef characteristic) async* {
    try {
      final resolved = await _resolveCharacteristic(characteristic);
      yield* resolved.onValueReceived;
    } catch (error, stackTrace) {
      Error.throwWithStackTrace(
        classifyFlutterBluePlusFailure(
          error,
          operation: BleOperation.subscribe,
        ),
        stackTrace,
      );
    }
  }

  @override
  Future<void> removeBond() async {
    await _runBleOperation<void>(BleOperation.removeBond, () async {
      if (kIsWeb || !Platform.isAndroid) {
        return;
      }
      final state = await currentBondState();
      if (state == BleBondState.unbonded) {
        return;
      }
      await removeBondWithPluginTimeout<void>(
        (timeoutSeconds) => _device.removeBond(timeout: timeoutSeconds),
        timeout: operationTimeout,
      );
    });
  }

  @override
  Future<void> disconnect() async {
    await _runBleOperation<void>(BleOperation.disconnect, () async {
      if (_device.isConnected) {
        await disconnectWithPluginTimeout<void>(
          (timeoutSeconds) => _device.disconnect(timeout: timeoutSeconds),
          timeout: operationTimeout,
        );
        // A native "already disconnected" result can complete without a
        // corresponding disconnect event. Never mistake a stale live link
        // for completion of an accepted sensor-side request.
        if (_device.isConnected) {
          throw BleFailure(
            kind: BleFailureKind.unexpected,
            operation: BleOperation.disconnect,
            diagnosticCode: 'fbp.disconnect.unconfirmed',
          );
        }
      }
    });
  }

  Future<T> _runBleOperation<T>(
    BleOperation operation,
    Future<T> Function() action,
  ) async {
    try {
      return await action();
    } catch (error, stackTrace) {
      Error.throwWithStackTrace(
        classifyFlutterBluePlusFailure(error, operation: operation),
        stackTrace,
      );
    }
  }

  Future<fbp.BluetoothCharacteristic> _resolveCharacteristic(
    BleCharacteristicRef characteristic,
  ) async {
    final key = _characteristicKey(
      characteristic.serviceUuid,
      characteristic.characteristicUuid,
    );
    final cached = _characteristics[key];
    if (cached != null) {
      return cached;
    }
    final knownServices = _device.servicesList;
    if (knownServices.isNotEmpty) {
      _cacheServices(knownServices);
      final updated = _characteristics[key];
      if (updated != null) {
        return updated;
      }
    }
    await discoverServices();
    final resolved = _characteristics[key];
    if (resolved == null) {
      throw StateError(
        'Characteristic ${characteristic.characteristicUuid} not found on '
        'service ${characteristic.serviceUuid} for $deviceId.',
      );
    }
    return resolved;
  }

  // The plugin resolves writes through the characteristic's own peer and
  // service fields. Reject a mismatched handle instead of relabelling it.
  bool _belongsToService(
    fbp.BluetoothService service,
    fbp.BluetoothCharacteristic ref,
  ) =>
      service.remoteId == _device.remoteId &&
      ref.remoteId == _device.remoteId &&
      ref.serviceUuid == service.uuid &&
      ref.primaryServiceUuid == service.primaryServiceUuid;

  void _cacheServices(List<fbp.BluetoothService> services) {
    // Discovery after establishing a bond can return new native
    // characteristic objects. Never retain pre-bond handles that are absent
    // from the refreshed service table.
    final refreshedCharacteristics = <String, fbp.BluetoothCharacteristic>{};
    for (final service in services) {
      if (!service.isPrimary) continue;
      final serviceUuid = _normalizeUuid(service.uuid.toString());
      for (final characteristic in service.characteristics) {
        if (!_belongsToService(service, characteristic)) continue;
        refreshedCharacteristics[_characteristicKey(
              serviceUuid,
              _normalizeUuid(characteristic.uuid.toString()),
            )] =
            characteristic;
      }
    }
    _characteristics
      ..clear()
      ..addAll(refreshedCharacteristics);
  }

  String _characteristicKey(String serviceUuid, String characteristicUuid) {
    return '${_normalizeUuid(serviceUuid)}|${_normalizeUuid(characteristicUuid)}';
  }
}

/// Completes Android bonding even when the plugin loses its GATT connection
/// after Android has already persisted the OS bond.
///
/// flutter_blue_plus races its bond-state response with the GATT connection
/// stream. Some Android stacks disconnect GATT as the bond completes, causing
/// `createBond` to throw `deviceIsDisconnected` even though the cached OS bond
/// state is already `bonded`. Only that exact plugin failure is reconciled;
/// rejection, timeout, and all other failures retain their original meaning.
Future<void> ensureAndroidBond({
  required Future<BleBondState> Function() currentState,
  required Stream<AndroidBondStateObservation> bondStates,
  required Future<void> Function() createBond,
  required Duration reconciliationTimeout,
}) async {
  final initialState = await currentState();
  if (initialState == BleBondState.bonded) {
    return;
  }
  final outcomeObserver = _AndroidBondOutcomeObserver(
    bondStates,
    reconciliationTimeout,
  );
  try {
    if (initialState == BleBondState.bonding) {
      _throwIfBondDidNotComplete(await outcomeObserver.result);
      return;
    }

    try {
      await createBond();
    } catch (error, stackTrace) {
      if (!_isGattDisconnectDuringCreateBond(error)) {
        Error.throwWithStackTrace(error, stackTrace);
      }
      _throwIfBondDidNotComplete(await outcomeObserver.result);
    }
  } finally {
    await outcomeObserver.cancel();
  }
}

typedef AndroidBondStateObservation = ({
  BleBondState state,
  BleBondState? previousState,
});

typedef _AndroidBondOutcomeResult = ({
  AndroidBondStateObservation? outcome,
  Object? error,
  StackTrace? stackTrace,
});

class _AndroidBondOutcomeObserver {
  _AndroidBondOutcomeObserver(
    Stream<AndroidBondStateObservation> bondStates,
    Duration timeout,
  ) {
    _timer = Timer(timeout, () {
      _complete(
        error: BleFailure(
          kind: BleFailureKind.bondTimedOut,
          operation: BleOperation.bond,
          diagnosticCode: 'fbp.bond.reconcile-timeout',
        ),
        stackTrace: StackTrace.current,
      );
    });
    _subscription = bondStates.listen(
      _handleObservation,
      onError: _handleError,
    );
  }

  final Completer<_AndroidBondOutcomeResult> _result =
      Completer<_AndroidBondOutcomeResult>();
  late final StreamSubscription<AndroidBondStateObservation> _subscription;
  late final Timer _timer;
  bool _sawBonding = false;

  Future<_AndroidBondOutcomeResult> get result => _result.future;

  void _handleObservation(AndroidBondStateObservation observation) {
    if (observation.state == BleBondState.bonding) {
      _sawBonding = true;
      return;
    }
    if (observation.state == BleBondState.bonded ||
        observation.state == BleBondState.unbonded &&
            (_sawBonding ||
                observation.previousState == BleBondState.bonding)) {
      _complete(outcome: observation);
    }
  }

  void _handleError(Object error, StackTrace stackTrace) {
    _complete(error: error, stackTrace: stackTrace);
  }

  void _complete({
    AndroidBondStateObservation? outcome,
    Object? error,
    StackTrace? stackTrace,
  }) {
    if (_result.isCompleted) {
      return;
    }
    _timer.cancel();
    _result.complete((outcome: outcome, error: error, stackTrace: stackTrace));
  }

  Future<void> cancel() async {
    _timer.cancel();
    await _subscription.cancel();
  }
}

void _throwIfBondDidNotComplete(_AndroidBondOutcomeResult result) {
  final error = result.error;
  if (error != null) {
    Error.throwWithStackTrace(error, result.stackTrace ?? StackTrace.current);
  }
  final outcome = result.outcome;
  if (outcome == null) {
    throw StateError('Bond outcome completed without a value');
  }
  if (outcome.state != BleBondState.bonded) {
    throw BleFailure(
      kind: BleFailureKind.bondRejected,
      operation: BleOperation.bond,
      diagnosticCode: 'fbp.bond.not-completed',
    );
  }
}

bool _isGattDisconnectDuringCreateBond(Object error) {
  return error is fbp.FlutterBluePlusException &&
      error.platform == fbp.ErrorPlatform.fbp &&
      error.function == 'createBond' &&
      error.code == fbp.FbpErrorCode.deviceIsDisconnected.index;
}

BleBondState _mapBondState(fbp.BluetoothBondState state) => switch (state) {
  fbp.BluetoothBondState.none => BleBondState.unbonded,
  fbp.BluetoothBondState.bonding => BleBondState.bonding,
  fbp.BluetoothBondState.bonded => BleBondState.bonded,
};

BleBondState? _mapOptionalBondState(fbp.BluetoothBondState? state) {
  return state == null ? null : _mapBondState(state);
}

String _normalizeUuid(String value) => value.toUpperCase();

int _flutterBluePlusTimeoutSeconds(Duration timeout) {
  if (timeout <= Duration.zero) {
    throw ArgumentError.value(timeout, 'timeout', 'must be greater than zero');
  }
  return (timeout.inMicroseconds + Duration.microsecondsPerSecond - 1) ~/
      Duration.microsecondsPerSecond;
}

/// Converts plugin/native failures into identifier-free transport failures.
///
/// Native descriptions are inspected only for classification. They are never
/// copied into [BleFailure] because some Android BLE errors include a remote
/// address or characteristic identifier.
BleFailure classifyFlutterBluePlusFailure(
  Object error, {
  required BleOperation operation,
}) {
  if (error is BleFailure) {
    return error;
  }
  if (error is TimeoutException) {
    final kind = switch (operation) {
      BleOperation.adapter => BleFailureKind.bluetoothUnavailable,
      BleOperation.bond => BleFailureKind.bondTimedOut,
      _ => BleFailureKind.operationTimedOut,
    };
    return BleFailure(
      kind: kind,
      operation: operation,
      diagnosticCode: 'dart.${operation.name}.timeout.${kind.name}',
    );
  }

  if (error is fbp.FlutterBluePlusException) {
    final safeFunction = _safePluginFunction(error.function, operation);
    final kind = _classifyBleFailureKind(
      operation: operation,
      signal: '${error.function} ${error.description ?? ''}',
      pluginCode: error.code,
      usesFbpErrorCodes: error.platform == fbp.ErrorPlatform.fbp,
    );
    return BleFailure(
      kind: kind,
      operation: operation,
      diagnosticCode:
          'fbp.${error.platform.name}.$safeFunction.'
          '${error.code ?? 'none'}.${kind.name}',
    );
  }

  if (error is PlatformException) {
    final safeFunction = _safePluginFunction(error.code, operation);
    final kind = _classifyBleFailureKind(
      operation: operation,
      signal: '${error.code} ${error.message ?? ''}',
    );
    return BleFailure(
      kind: kind,
      operation: operation,
      diagnosticCode: 'platform.$safeFunction.${kind.name}',
    );
  }

  final kind = _classifyBleFailureKind(
    operation: operation,
    signal: error.toString(),
  );
  return BleFailure(
    kind: kind,
    operation: operation,
    diagnosticCode: 'ble.${operation.name}.${kind.name}',
  );
}

BleFailureKind _classifyBleFailureKind({
  required BleOperation operation,
  required String signal,
  int? pluginCode,
  bool usesFbpErrorCodes = false,
}) {
  final normalized = signal.toLowerCase();
  final isBondOperation = operation == BleOperation.bond;

  if ((usesFbpErrorCodes &&
          pluginCode == fbp.FbpErrorCode.adapterIsOff.index) ||
      normalized.contains('bluetooth must be turned on') ||
      normalized.contains('adapter is off') ||
      normalized.contains('bluetooth_not_enabled')) {
    return BleFailureKind.bluetoothOff;
  }
  if (normalized.contains('permission') ||
      normalized.contains('unauthorized') ||
      normalized.contains('not allowed') ||
      normalized.contains('location services are required')) {
    return BleFailureKind.permissionRequired;
  }
  if (normalized.contains('not supported') ||
      normalized.contains('unavailable') ||
      normalized.contains('scanner() is null') ||
      normalized.contains('getbluetoothlescanner() is null')) {
    return BleFailureKind.bluetoothUnavailable;
  }
  if (isBondOperation &&
      ((usesFbpErrorCodes && pluginCode == fbp.FbpErrorCode.timeout.index) ||
          normalized.contains('timed out') ||
          normalized.contains('timeout'))) {
    return BleFailureKind.bondTimedOut;
  }
  if ((isBondOperation &&
          (normalized.contains('device.createbond() returned false') ||
              normalized.contains('device is disconnected'))) ||
      normalized.contains('gatt_busy') ||
      normalized.contains('gatt error: 133') ||
      normalized.contains('gatt_error (133)') ||
      normalized.contains('android-code: 133') ||
      (!usesFbpErrorCodes &&
          operation == BleOperation.connect &&
          pluginCode == 133) ||
      normalized.contains('connect') && normalized.contains(' 133')) {
    return BleFailureKind.sensorPossiblyInUse;
  }
  if (normalized.contains('auth_fail') ||
      normalized.contains('insufficient_authentication') ||
      normalized.contains('insufficient_encryption') ||
      normalized.contains('authentication required')) {
    return BleFailureKind.bondRejected;
  }
  if (isBondOperation &&
      ((usesFbpErrorCodes &&
              (pluginCode == fbp.FbpErrorCode.userRejected.index ||
                  pluginCode == fbp.FbpErrorCode.createBondFailed.index)) ||
          normalized.contains('failed to create bond') ||
          normalized.contains('bond-none') ||
          normalized.contains('auth_fail') ||
          normalized.contains('insufficient_authentication') ||
          normalized.contains('insufficient_encryption'))) {
    return BleFailureKind.bondRejected;
  }
  if ((usesFbpErrorCodes &&
          pluginCode == fbp.FbpErrorCode.deviceIsDisconnected.index) ||
      normalized.contains('device is disconnected') ||
      normalized.contains('disconnected')) {
    return BleFailureKind.deviceDisconnected;
  }
  if ((usesFbpErrorCodes && pluginCode == fbp.FbpErrorCode.timeout.index) ||
      normalized.contains('timed out') ||
      normalized.contains('timeout')) {
    return BleFailureKind.operationTimedOut;
  }
  return BleFailureKind.unexpected;
}

String _safePluginFunction(String value, BleOperation fallback) {
  return switch (value) {
    'scan' || 'startScan' => 'scan',
    'connect' => 'connect',
    'discoverServices' => 'discover-services',
    'createBond' || 'getBondState' || 'bondState' => 'bond',
    'requestMtu' => 'request-mtu',
    'readCharacteristic' => 'read',
    'writeCharacteristic' => 'write',
    'setNotifyValue' => 'subscribe',
    'removeBond' => 'remove-bond',
    'disconnect' => 'disconnect',
    _ => fallback.name,
  };
}
