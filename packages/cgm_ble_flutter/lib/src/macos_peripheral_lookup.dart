import 'dart:async';

import 'package:cgm_ble/cgm_ble.dart';
import 'package:flutter/services.dart';

import 'scan_cleanup.dart';

/// Coordinates access to the plugin's single scanner across transport instances.
class MacosPeripheralLookup {
  Object? _discoveryOwner;
  Completer<void>? _lookupFinished;
  String? _missingDeviceId;

  void observedAdvertisement(String deviceId) {
    if (_missingDeviceId == deviceId) _missingDeviceId = null;
  }

  Future<void>? beginDiscovery(Object owner) {
    _discoveryOwner = owner;
    return _lookupFinished?.future;
  }

  bool ownsDiscovery(Object owner) => identical(_discoveryOwner, owner);

  void endDiscovery(Object owner) {
    if (ownsDiscovery(owner)) _discoveryOwner = null;
  }

  Future<void> connect({
    required String deviceId,
    required Duration timeout,
    required Future<void> Function() directConnect,
    required bool Function() isScanning,
    required Stream<String> Function() advertisements,
    required Future<void> Function(String) startScan,
    required Future<void> Function() stopScan,
  }) async {
    // Darwin retrieves a peripheral by its CoreBluetooth UUID before connecting.
    // Only this exact lookup failure is recoverable by scanning.
    Future<bool> connectKnownPeripheral() async {
      try {
        await directConnect();
        return true;
      } on PlatformException catch (error) {
        if (error.code == 'connect' &&
            error.message == 'Peripheral not found') {
          // The plugin waits for a connection event that a cache miss never
          // sends. Probe this ID again only after CoreBluetooth observes it.
          _missingDeviceId = deviceId;
          return false;
        }
        rethrow;
      }
    }

    if (_missingDeviceId != deviceId && await connectKnownPeripheral()) return;

    final absent = BleFailure(
      kind: BleFailureKind.deviceDisconnected,
      operation: BleOperation.connect,
      diagnosticCode: 'macos.connect.peripheral-absent',
    );
    if (_discoveryOwner != null || _lookupFinished != null || isScanning()) {
      throw absent;
    }
    final lease = Completer<void>();
    _lookupFinished = lease;
    try {
      final found = Completer<void>();
      final subscription = advertisements().listen(
        (id) {
          if (id == deviceId && !found.isCompleted) found.complete();
        },
        onError: (Object error, StackTrace stack) {
          if (!found.isCompleted) found.completeError(error, stack);
        },
        onDone: () {
          if (!found.isCompleted) found.completeError(absent);
        },
      );
      try {
        // Listen before starting so the first advertisement cannot be missed.
        // The plugin serializes stopScan with a start still in progress.
        await Future.wait<void>([
          found.future,
          Future.sync(() => startScan(deviceId)),
        ], eagerError: true).timeout(timeout, onTimeout: () => throw absent);
      } finally {
        try {
          await releaseScanResources(
            stop: stopScan,
            cancelResults: subscription.cancel,
          );
        } on TimeoutException {
          throw BleFailure(
            kind: BleFailureKind.operationTimedOut,
            operation: BleOperation.scan,
            diagnosticCode: 'macos.lookup.cleanup-timeout',
          );
        }
      }
    } finally {
      _lookupFinished = null;
      lease.complete();
    }

    // Retry only the saved identifier. No other advertised field is identity.
    observedAdvertisement(deviceId);
    if (!await connectKnownPeripheral()) throw absent;
  }
}
