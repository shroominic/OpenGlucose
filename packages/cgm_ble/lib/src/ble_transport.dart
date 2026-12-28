enum BleConnectionState { connecting, connected, disconnected }

enum BleBondState { unknown, unbonded, bonding, bonded }

class BleManufacturerData {
  const BleManufacturerData({required this.companyId, required this.bytes});

  final int companyId;
  final List<int> bytes;
}

class BleScanResult {
  const BleScanResult({
    required this.deviceId,
    required this.deviceName,
    required this.rssi,
    this.connectable,
    this.serviceUuids = const <String>[],
    this.manufacturerData = const <BleManufacturerData>[],
    this.serviceData = const <String, List<int>>{},
  });

  final String deviceId;
  final String deviceName;
  final int rssi;

  /// Whether this advertisement accepts connections. Null means unknown.
  /// A false value does not establish a bond or a connection to another host.
  final bool? connectable;
  final List<String> serviceUuids;
  final List<BleManufacturerData> manufacturerData;
  final Map<String, List<int>> serviceData;
}

class BleCharacteristicProperties {
  const BleCharacteristicProperties({
    this.read = false,
    this.write = false,
    this.writeWithoutResponse = false,
    this.notify = false,
    this.indicate = false,
  });

  final bool read;
  final bool write;
  final bool writeWithoutResponse;
  final bool notify;
  final bool indicate;
}

class BleCharacteristicRef {
  const BleCharacteristicRef({
    required this.serviceUuid,
    required this.characteristicUuid,
    this.properties = const BleCharacteristicProperties(),
  });

  final String serviceUuid;
  final String characteristicUuid;
  final BleCharacteristicProperties properties;

  BleCharacteristicRef copyWith({
    String? serviceUuid,
    String? characteristicUuid,
    BleCharacteristicProperties? properties,
  }) {
    return BleCharacteristicRef(
      serviceUuid: serviceUuid ?? this.serviceUuid,
      characteristicUuid: characteristicUuid ?? this.characteristicUuid,
      properties: properties ?? this.properties,
    );
  }
}

class BleService {
  const BleService({required this.uuid, required this.characteristics});

  final String uuid;
  final List<BleCharacteristicRef> characteristics;
}

abstract interface class BleTransport {
  Stream<BleScanResult> scan({
    Duration? timeout,
    bool allowDuplicates = true,
    List<String>? withServices,
  });

  Future<BleConnection> connect(
    String deviceId, {
    Duration timeout = const Duration(seconds: 10),
  });
}

/// Positive observations about this host. A bond does not imply a live link,
/// and a system connection need not belong to the current application.
enum BleLocalConnection { paired, connected }

/// Optional read-only hints for an existing scan. Return only exact matches
/// from [deviceIds]. Missing observations are unknown. Never connect, pair,
/// request a permission or return an inventory of unrelated devices.
abstract interface class BleLocalConnectionLookup implements BleTransport {
  Future<Map<String, BleLocalConnection>> localConnections({
    required Set<String> deviceIds,
    required List<String> withServices,
  });
}

abstract interface class BleConnection {
  String get deviceId;
  Stream<BleConnectionState> get connectionStates;

  /// True only if this host can inspect and remove the local Bluetooth bond.
  bool get supportsBondLifecycle;

  Future<void> ensureBonded();

  Future<BleBondState> currentBondState();

  Future<void> requestMtu(int mtu);

  Future<List<BleService>> discoverServices();

  Future<List<int>> read(BleCharacteristicRef characteristic);

  /// Writes [value] and, unless [withoutResponse] is true, completes only
  /// after the peer's ATT Write Response confirms acceptance.
  ///
  /// A timeout or disconnect before that response has an unknown outcome.
  /// Callers must not retry an irreversible write automatically.
  Future<void> write(
    BleCharacteristicRef characteristic,
    List<int> value, {
    bool withoutResponse = false,
  });

  Future<void> setNotify(BleCharacteristicRef characteristic, bool enabled);

  Stream<List<int>> notifications(BleCharacteristicRef characteristic);

  Future<void> removeBond();

  Future<void> disconnect();
}

/// Optional support for a sensor-side release on hosts that cannot inspect
/// or delete a local pairing. A successful write confirms only peer acceptance.
/// [disconnect] must then wait for link closure or throw. The caller remains
/// responsible for confirming any required cleanup in system settings.
abstract interface class BleSensorBondRelease implements BleConnection {
  bool get supportsSensorBondRelease;
}
