import 'package:cgm_core/cgm_core.dart';
import 'package:test/test.dart';

const _device = CgmSensorVariantSource.deviceInformation;
const _patch = CgmSensorVariantSource.nfcPatchInfo;

CgmSensorProfile<String> _route({
  String value = 'decoder-a',
  String? manufacturer = 'Synthetic A',
  String family = 'family-a',
  String? model = 'Shared model',
  String? firmware = 'R-01',
  String? software,
  CgmSensorVariantSource source = _device,
}) => CgmSensorProfile(
  value: value,
  manufacturer: manufacturer,
  protocolFamily: family,
  model: model,
  firmwareRevision: firmware,
  softwareRevision: software,
  source: source,
);

CgmSensorVariant _seen({
  String? manufacturer = 'Synthetic A',
  String family = 'family-a',
  String? model = 'Shared model',
  String? firmware = 'R-01',
  String? software,
  CgmSensorVariantSource source = _device,
}) => CgmSensorVariant(
  manufacturer: manufacturer,
  protocolFamily: family,
  model: model,
  firmwareRevision: firmware,
  softwareRevision: software,
  source: source,
);

void main() {
  test('same model and revision stay isolated by maker and protocol', () {
    final router = CgmFirmwareRouter([
      _route(),
      _route(manufacturer: 'Synthetic B', value: 'decoder-b'),
      _route(family: 'family-b', value: 'decoder-c'),
    ]);
    expect(router.select(_seen()), 'decoder-a');
    expect(router.select(_seen(manufacturer: 'Synthetic B')), 'decoder-b');
    expect(router.select(_seen(family: 'family-b')), 'decoder-c');
    for (final other in [
      _seen(manufacturer: 'Synthetic B', family: 'family-b'),
      _seen(manufacturer: 'synthetic a'),
      _seen(manufacturer: null),
      _seen(manufacturer: 'unknown'),
      _seen(model: 'Other model'),
      _seen(source: _patch),
      _seen(source: CgmSensorVariantSource.unknown),
    ]) {
      expect(router.select(other), isNull);
    }
  });

  test('software routes only apply when firmware is absent', () {
    final router = CgmFirmwareRouter([
      _route(),
      _route(firmware: 'R-02', value: 'decoder-b'),
      _route(firmware: null, software: 'S-01', value: 'software-only'),
    ]);
    expect(router.select(_seen(software: 'S-01')), 'decoder-a');
    expect(router.select(_seen(firmware: 'R-02')), 'decoder-b');
    expect(
      router.select(_seen(firmware: null, software: 'S-01')),
      'software-only',
    );
    for (final revision in ['R-1', 'R-03', 'r-01', 'unknown', '', ' R-01']) {
      expect(
        router.select(_seen(firmware: revision, software: 'S-01')),
        isNull,
      );
    }
    for (final revision in [null, 'S-1', 's-01', 'R-01']) {
      expect(router.select(_seen(firmware: null, software: revision)), isNull);
    }
  });

  test('a route that requires both revisions checks them independently', () {
    final router = CgmFirmwareRouter([_route(software: 'S-01')]);
    expect(router.select(_seen(software: 'S-01')), 'decoder-a');
    expect(router.select(_seen()), isNull);
    expect(router.select(_seen(software: 'S-02')), isNull);
    expect(router.select(_seen(firmware: null, software: 'S-01')), isNull);
    expect(router.select(_seen(firmware: 'S-01', software: 'R-01')), isNull);
  });

  test('NFC routes can require a variant code without a model', () {
    final router = CgmFirmwareRouter([
      const CgmSensorProfile(
        value: 7,
        manufacturer: 'Synthetic A',
        protocolFamily: 'family-a',
        source: _patch,
        variantCode: 'V',
        hardwareRevision: 'H',
        firmwareRevision: 'F',
        securityGeneration: 'G',
        region: 'M',
      ),
    ]);
    CgmSensorVariant patch({
      String? code = 'V',
      String? hardware = 'H',
      String? generation = 'G',
      String? region = 'M',
    }) => CgmSensorVariant(
      manufacturer: 'Synthetic A',
      protocolFamily: 'family-a',
      source: _patch,
      variantCode: code,
      hardwareRevision: hardware,
      firmwareRevision: 'F',
      securityGeneration: generation,
      region: region,
    );

    expect(router.select(patch()), 7);
    for (final mismatch in [null, 'other']) {
      expect(router.select(patch(code: mismatch)), isNull);
      expect(router.select(patch(hardware: mismatch)), isNull);
      expect(router.select(patch(generation: mismatch)), isNull);
      expect(router.select(patch(region: mismatch)), isNull);
    }
  });

  test('general discovery rules cannot become broad firmware routes', () {
    final discovery = _route(manufacturer: null, firmware: null);
    expect(matchCgmSensorProfile(_seen(), [discovery]), 'decoder-a');
    for (final invalid in [
      discovery,
      _route(manufacturer: null),
      _route(model: null),
      _route(firmware: null),
      _route(source: CgmSensorVariantSource.unknown),
      _route(family: 'Unknown'),
      _route(manufacturer: ' Synthetic A'),
      _route(manufacturer: 'x' * 129),
      _route(model: ' '),
      _route(firmware: 'UNKNOWN'),
      _route(software: 'S\u0000'),
    ]) {
      expect(() => CgmFirmwareRouter([_route(), invalid]), throwsArgumentError);
    }
  });

  test('overlap and duplicate rules fail closed in either order', () {
    final general = _route();
    final specific = _route(software: 'S-01', value: 'more-specific');
    for (final routes in [
      [general, specific],
      [specific, general],
      [general, general],
    ]) {
      expect(CgmFirmwareRouter(routes).select(_seen(software: 'S-01')), isNull);
    }
  });

  test('a selected route is never replayed from missing or stored data', () {
    final profiles = [_route()];
    final router = CgmFirmwareRouter(profiles);
    profiles.clear();
    final fresh = _seen();
    expect(router.select(fresh), 'decoder-a');
    final stored = CgmSensorVariant.fromJson({
      ...fresh.toJson(),
      'restored': false,
      'verified': true,
    });
    expect(stored.manufacturer, 'Synthetic A');
    expect(stored.toJson(), fresh.toJson());
    expect(stored.toString(), isNot(contains('Synthetic A')));
    expect(router.select(stored), isNull);
    expect(router.select(null), isNull);
    expect(router.select(_seen(firmware: 'R-09')), isNull);
    expect(router.select(_seen()), 'decoder-a');
  });

  test('older archives and malformed manufacturer data stay anonymous', () {
    final legacy = _seen(manufacturer: null).toJson();
    expect(legacy, isNot(contains('manufacturer')));
    expect(CgmSensorVariant.fromJson(legacy).toJson(), legacy);
    for (final invalid in [false, ' ', 'x' * 129, 'a\nb']) {
      final restored = CgmSensorVariant.fromJson({
        ...legacy,
        'manufacturer': invalid,
      });
      expect(restored.manufacturer, isNull);
      expect(restored.toJson(), legacy);
    }
  });
}
