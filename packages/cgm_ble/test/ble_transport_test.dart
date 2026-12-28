import 'package:cgm_ble/cgm_ble.dart';
import 'package:test/test.dart';

void main() {
  test('existing transports and advertisements can omit local hints', () {
    const observation = BleScanResult(
      deviceId: 'fixture',
      deviceName: '',
      rssi: -48,
    );
    expect(observation.connectable, isNull);
    expect(_LegacyTransport(), isNot(isA<BleLocalConnectionLookup>()));
  });

  test('sensor-side release is opt-in and independent of local bonding', () {
    final BleConnection legacy = _LegacyConnection();
    expect(legacy, isNot(isA<BleSensorBondRelease>()));
    final BleConnection manual = _ManualCleanupConnection();
    expect(manual.supportsBondLifecycle, isFalse);
    expect((manual as BleSensorBondRelease).supportsSensorBondRelease, isTrue);
  });

  test('characteristic refs preserve service and characteristic uuids', () {
    const ref = BleCharacteristicRef(
      serviceUuid: '181F',
      characteristicUuid: '2AA9',
    );
    expect(ref.serviceUuid, '181F');
    expect(ref.characteristicUuid, '2AA9');
  });
}

class _LegacyTransport implements BleTransport {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _LegacyConnection implements BleConnection {
  @override
  bool get supportsBondLifecycle => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ManualCleanupConnection extends _LegacyConnection
    implements BleSensorBondRelease {
  @override
  bool get supportsSensorBondRelease => true;
}
