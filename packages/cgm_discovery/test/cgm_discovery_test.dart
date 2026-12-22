import 'package:cgm_ble/cgm_ble.dart';
import 'package:cgm_cbio/cgm_cbio.dart' show CbioUuids;
import 'package:cgm_discovery/cgm_discovery.dart';
import 'package:test/test.dart';

const _sibionics = BetaSensorFamily.sibionics;
const _anytime = BetaSensorFamily.anytime;
const _libre = BetaSensorFamily.libre;
const _syntheticName = 'Anytime0000000000';
const _ct5 = '00001000-1212-efde-1523-785feabcd123';
const _ct5Input = '00001001-1212-efde-1523-785feabcd123';
const _ct5Output = '00001002-1212-efde-1523-785feabcd123';
const _notify = BleCharacteristicProperties(notify: true);
const _indicate = BleCharacteristicProperties(indicate: true);
const _write = BleCharacteristicProperties(write: true);
const _unconfirmed = BleCharacteristicProperties(writeWithoutResponse: true);
const _readOnly = BleCharacteristicProperties(read: true);

BleScanResult _scan({
  String id = 'synthetic-device',
  String name = 'synthetic-name',
  List<String> services = const [],
  Map<String, List<int>> serviceData = const {},
}) => BleScanResult(
  deviceId: id,
  deviceName: name,
  rssi: -50,
  serviceUuids: services,
  serviceData: serviceData,
);

BleService _service({
  String service = 'FF30',
  String input = 'FF31',
  String output = 'FF32',
  BleCharacteristicProperties receive = _notify,
  BleCharacteristicProperties command = _write,
}) => BleService(
  uuid: service,
  characteristics: [
    BleCharacteristicRef(
      serviceUuid: service,
      characteristicUuid: input,
      properties: receive,
    ),
    BleCharacteristicRef(
      serviceUuid: service,
      characteristicUuid: output,
      properties: command,
    ),
  ],
);

void main() {
  group('advertisement evidence', () {
    test('only exact FF30 service variants suggest SIBIONICS', () {
      for (final uuid in [
        'FF30',
        '0000ff30',
        CbioUuids.service.toUpperCase(),
      ]) {
        expect(_sibionics.discover(_scan(services: [uuid])), isNotNull);
      }
      for (final uuid in [
        '',
        'FF31',
        'FF32',
        '181f',
        '0xff30',
        '0000ff30-0000-1000-8000-00805f9b34fa',
      ]) {
        expect(
          _sibionics.discover(_scan(name: 'SIBIONICS', services: [uuid])),
          isNull,
        );
      }
    });

    test(
      'only the exact case-sensitive Anytime name and ten ASCII digits match',
      () {
        expect(_anytime.discover(_scan(name: _syntheticName)), isNotNull);
        for (final name in [
          '',
          'Anytime',
          _syntheticName.toLowerCase(),
          _syntheticName.substring(0, _syntheticName.length - 1),
          '${_syntheticName}1',
          ' $_syntheticName',
          '$_syntheticName ',
          '$_syntheticName\n',
          'Anytime000000000A',
          'Anytime000000000０',
        ]) {
          expect(
            _anytime.discover(_scan(name: name, services: [_ct5])),
            isNull,
          );
        }
      },
    );

    test(
      'Libre uses only the exact advertised FDE3 service or service data key',
      () {
        for (final uuid in [
          'FDE3',
          '0000fde3',
          '0000FDE3-0000-1000-8000-00805F9B34FB',
        ]) {
          expect(_libre.discover(_scan(services: [uuid])), isNotNull);
          expect(_libre.discover(_scan(serviceData: {uuid: []})), isNotNull);
        }
        for (final uuid in [
          '',
          '181f',
          'FDE4',
          'FDE3-extra',
          '0000fde3-0000-1000-8000-00805f9b34fa',
        ]) {
          expect(
            _libre.discover(
              _scan(
                name: 'FreeStyle Libre',
                services: [uuid],
                serviceData: {
                  uuid: [0xfd, 0xe3],
                },
              ),
            ),
            isNull,
          );
        }
      },
    );

    test('missing transport IDs cannot produce candidates', () {
      for (final id in ['', '  ']) {
        final scan = _scan(
          id: id,
          name: _syntheticName,
          services: ['FF30', 'FDE3'],
        );
        for (final family in BetaSensorFamily.values) {
          expect(family.discover(scan), isNull);
        }
      }
    });

    test(
      'overlap is visible to the registry and never resolved by priority',
      () {
        final scan = _scan(name: _syntheticName, services: ['FF30', 'FDE3']);
        final matches = BetaSensorFamily.values.where(
          (family) => family.discover(scan) != null,
        );
        expect(matches, containsAll([_anytime, _libre, _sibionics]));
      },
    );

    test(
      'candidate labels omit private data and claim no model or capability',
      () {
        final expected = {
          _sibionics: (
            'beta-check-sibionics',
            'SIBIONICS',
            _scan(services: ['ff30']),
          ),
          _anytime: (
            'beta-check-anytime',
            'Yuwell Anytime',
            _scan(name: _syntheticName),
          ),
          _libre: (
            'beta-check-libre',
            'FreeStyle Libre',
            _scan(services: ['fde3']),
          ),
        };
        for (final entry in expected.entries) {
          final (driverId, label, scan) = entry.value;
          final sensor = entry.key.discover(scan)!;
          expect(sensor.driverId, driverId);
          expect(sensor.displayName, label);
          expect(sensor.rssi, scan.rssi);
          expect(sensor.deviceId, scan.deviceId);
          expect(sensor.storageKey, startsWith('$driverId:'));
          expect(sensor.advertisement, isNull);
          expect(sensor.metadata, isEmpty);
          expect(sensor.notes, isNull);
          final capabilities =
              sensor.toJson()['capabilities']! as Map<String, Object?>;
          expect(capabilities.values, everyElement(isFalse));
        }
      },
    );
  });

  group('GATT layout inspection', () {
    test(
      'SIBIONICS accepts short and expanded service and characteristic UUIDs',
      () {
        expect(_sibionics.canCheck, isTrue);
        expect(_sibionics.matchesServices([_service()]), isTrue);
        expect(
          _sibionics.matchesServices([
            _service(
              service: CbioUuids.service.toUpperCase(),
              input: '0000ff31',
              output: CbioUuids.command,
              receive: _indicate,
            ),
          ]),
          isTrue,
        );
        expect(
          _sibionics.matchesServices([_service(command: _unconfirmed)]),
          isFalse,
        );
      },
    );

    test('CT5 accepts both write modes but never a Bluetooth base UUID', () {
      expect(_anytime.canCheck, isTrue);
      for (final output in [_write, _unconfirmed]) {
        for (final input in [_notify, _indicate]) {
          final service = _service(
            service: _ct5.toUpperCase(),
            input: _ct5Input,
            output: _ct5Output,
            receive: input,
            command: output,
          );
          expect(_anytime.matchesServices([service]), isTrue);
          expect(_sibionics.matchesServices([service]), isFalse);
        }
      }
      expect(
        _anytime.matchesServices([
          _service(service: '1000', input: '1001', output: '1002'),
        ]),
        isFalse,
      );
    });

    for (final (family, uuid, input, output) in [
      (_sibionics, 'ff30', 'ff31', 'ff32'),
      (_anytime, _ct5, _ct5Input, _ct5Output),
    ]) {
      test(
        '${family.name} rejects incomplete, ambiguous and mixed layouts',
        () {
          final service = _service(service: uuid, input: input, output: output);
          final [rx, tx] = service.characteristics;
          BleService layout(List<BleCharacteristicRef> refs) =>
              BleService(uuid: uuid, characteristics: refs);
          expect(family.matchesServices([]), isFalse);
          for (final invalid in [
            [service, service],
            [
              layout([rx]),
              layout([tx]),
            ],
            [
              layout([rx, rx, tx]),
            ],
            [
              layout([rx, tx, tx]),
            ],
            [
              layout([rx.copyWith(serviceUuid: 'foreign'), tx]),
            ],
            [
              layout([rx, tx.copyWith(serviceUuid: 'foreign')]),
            ],
            [
              layout([rx.copyWith(properties: _readOnly), tx]),
            ],
            [
              layout([rx, tx.copyWith(properties: _readOnly)]),
            ],
            [
              layout([rx.copyWith(characteristicUuid: 'foreign'), tx]),
            ],
            [
              layout([rx, tx.copyWith(characteristicUuid: 'foreign')]),
            ],
          ]) {
            expect(family.matchesServices(invalid), isFalse);
          }
        },
      );
    }

    test('Libre remains discovery only even with a supplied service table', () {
      expect(_libre.canCheck, isFalse);
      expect(
        _libre.matchesServices([_service(service: 'FDE3'), _service()]),
        isFalse,
      );
    });

    test('a service table cannot identify two competing families', () {
      final ambiguous = [
        _service(),
        _service(service: _ct5, input: _ct5Input, output: _ct5Output),
      ];
      for (final family in BetaSensorFamily.values) {
        expect(family.matchesServices(ambiguous), isFalse);
        expect(family.deviceInformation(ambiguous), isNull);
      }
      expect(
        _sibionics.matchesServices([
          _service(),
          const BleService(uuid: 'fde3', characteristics: []),
        ]),
        isFalse,
      );
    });
  });

  group('standard, self-reported Device Information', () {
    const model = BleCharacteristicRef(
      serviceUuid: '180A',
      characteristicUuid: '00002A24-0000-1000-8000-00805F9B34FB',
      properties: _readOnly,
    );
    final firmware = model.copyWith(characteristicUuid: '00002a26');
    final manufacturer = model.copyWith(characteristicUuid: '2a29');
    final serial = model.copyWith(characteristicUuid: '2a25');
    final software = model.copyWith(characteristicUuid: '2a28');
    final ct5 = _service(service: _ct5, input: _ct5Input, output: _ct5Output);
    BleService info(List<BleCharacteristicRef> fields) => BleService(
      uuid: '0000180a-0000-1000-8000-00805f9b34fb',
      characteristics: fields,
    );

    test('missing, duplicate and mismatched attributes disable the read', () {
      final normal = info([model]);
      for (final services in [
        [normal],
        [_service()],
        [_service(), normal, normal],
        [
          _service(),
          info([serial, firmware, software]),
        ],
        [
          _service(),
          info([model.copyWith(properties: _write)]),
        ],
        [
          _service(),
          info([model.copyWith(serviceUuid: '180f')]),
        ],
        [
          _service(),
          info([model, model.copyWith(characteristicUuid: '2a24')]),
        ],
        [
          _service(),
          info([model, manufacturer, manufacturer]),
        ],
        [
          _service(),
          info([model, manufacturer.copyWith(properties: _write)]),
        ],
      ]) {
        expect(_sibionics.deviceInformation(services), isNull);
      }
      expect(
        _anytime.deviceInformation([
          ct5,
          info([model, firmware, firmware]),
        ]),
        isNull,
      );
      expect(_libre.deviceInformation([_service(), normal]), isNull);
    });

    test(
      'a matching model cannot override contradictory manufacturer evidence',
      () {
        final plan = _sibionics.deviceInformation([
          _service(),
          info([serial, manufacturer, firmware, model, software]),
        ])!;
        expect(plan.model, same(model));
        expect(plan.manufacturer, same(manufacturer));
        expect(plan.firmware, isNull);
        for (final (name, expected) in [
          ('GS1', BetaSensorModel.sibionicsGs1),
          ('SIBIONICS GS3', BetaSensorModel.sibionicsGs3),
        ]) {
          expect(
            plan.classify(
              modelBytes: name.codeUnits,
              manufacturerBytes: 'Sibionics'.codeUnits,
            ),
            expected,
          );
          for (final other in [
            null,
            'Yuwell'.codeUnits,
            <int>[],
            [0xff],
            'SIBIONICS extra'.codeUnits,
          ]) {
            expect(
              plan.classify(
                modelBytes: name.codeUnits,
                manufacturerBytes: other,
              ),
              isNull,
            );
          }
        }
      },
    );

    test(
      'only whole, printable allowlisted model strings can leave the parser',
      () {
        final plan = _sibionics.deviceInformation([
          _service(),
          info([model]),
        ])!;
        for (final bytes in [
          <int>[],
          [-1],
          [257],
          [0x80],
          [...'GS1'.codeUnits, 0],
          'GS1\n'.codeUnits,
          'gs1'.codeUnits,
          'GS3 '.codeUnits,
          'GS11'.codeUnits,
          'Anytime 5P'.codeUnits,
          'GS1-synthetic'.codeUnits,
          List<int>.filled(200, 65),
        ]) {
          expect(plan.classify(modelBytes: bytes), isNull);
        }
        expect(
          plan.classify(modelBytes: 'GS3'.codeUnits),
          BetaSensorModel.sibionicsGs3,
        );
      },
    );

    test(
      'the two known 5P firmware names stay distinct, without guessing a revision',
      () {
        final plan = _anytime.deviceInformation([
          ct5,
          info([model, software, serial, firmware]),
        ])!;
        expect(plan.firmware, same(firmware));
        for (final (revision, expected) in [
          ('V1140', BetaSensorModel.anytime5pV1140),
          ('V1150', BetaSensorModel.anytime5pV1150),
          ('v1140', BetaSensorModel.anytime5p),
          ('V1150.x', BetaSensorModel.anytime5p),
          ('V1150\u0000', BetaSensorModel.anytime5p),
          ('V1160', BetaSensorModel.anytime5p),
        ]) {
          expect(
            plan.classify(
              modelBytes: 'Anytime 5P'.codeUnits,
              firmwareBytes: revision.codeUnits,
            ),
            expected,
          );
        }
        for (final name in ['CT5', 'GS1', 'GS3', '5P Plus']) {
          expect(
            plan.classify(
              modelBytes: name.codeUnits,
              firmwareBytes: 'V1140'.codeUnits,
            ),
            isNull,
          );
        }
        final withoutFirmware = _anytime.deviceInformation([
          ct5,
          info([model, software]),
        ])!;
        expect(withoutFirmware.firmware, isNull);
        expect(
          withoutFirmware.classify(
            modelBytes: '5P'.codeUnits,
            firmwareBytes: 'V1150'.codeUnits,
          ),
          BetaSensorModel.anytime5p,
        );
      },
    );
  });
}
