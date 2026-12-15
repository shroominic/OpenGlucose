import 'package:cgm_core/cgm_core.dart';
import 'package:test/test.dart';

void main() {
  const variant = CgmSensorVariant(
    protocolFamily: 'synthetic-family',
    source: CgmSensorVariantSource.deviceInformation,
    model: 'Synthetic model',
    softwareRevision: 'release-A/02',
  );

  test('unknown axes stay unknown and revisions remain opaque', () {
    final restored = CgmSensorVariant.fromJson(variant.toJson());
    expect(restored.toJson(), variant.toJson());
    expect(restored.region, isNull);
    expect(restored.hardwareRevision, isNull);
    expect(restored.firmwareRevision, isNull);
    expect(restored.securityGeneration, isNull);
    expect(restored.variantCode, isNull);
    expect(restored.softwareRevision, 'release-A/02');
    expect(restored.toJson(), isNot(contains('region')));
  });

  test('all descriptive axes survive an archive round trip', () {
    const complete = CgmSensorVariant(
      protocolFamily: 'synthetic-family',
      source: CgmSensorVariantSource.nfcPatchInfo,
      model: 'Synthetic model',
      variantCode: 'synthetic-variant',
      region: 'synthetic-region',
      hardwareRevision: 'hardware-A',
      firmwareRevision: 'firmware-B',
      softwareRevision: 'software-C',
      securityGeneration: 'synthetic-generation',
    );
    expect(
      CgmSensorVariant.fromJson(complete.toJson()).toJson(),
      complete.toJson(),
    );
  });

  test('unknown or malformed stored evidence does not gain authority', () {
    final restored = CgmSensorVariant.fromJson({
      'protocolFamily': 42,
      'source': 'verifiedAndAuthorized',
      'model': <String>['unexpected'],
      'variantCode': 'x' * 129,
      'region': '  ',
      'hardwareRevision': 'a\u0000b',
      'firmwareRevision': false,
      'softwareRevision': '  future-version  ',
    });
    expect(restored.protocolFamily, 'unknown');
    expect(restored.source, CgmSensorVariantSource.unknown);
    expect(restored.model, isNull);
    expect(restored.variantCode, isNull);
    expect(restored.region, isNull);
    expect(restored.hardwareRevision, isNull);
    expect(restored.firmwareRevision, isNull);
    expect(restored.softwareRevision, 'future-version');
    expect(restored.toString(), 'CgmSensorVariant(data: <redacted>)');
  });

  test('session updates preserve or explicitly clear identification', () {
    const info = CgmSessionInfo(sensorVariant: variant);
    final updated = info.copyWith(elapsedMinutes: 70);
    expect(updated.sensorVariant, same(variant));
    expect(updated.copyWith(clearSensorVariant: true).sensorVariant, isNull);
    expect(const CgmSessionInfo().sensorVariant, isNull);
    expect(updated.warmupMinutes, info.warmupMinutes);
    expect(updated.expectedLifetimeMinutes, info.expectedLifetimeMinutes);
  });

  test('only known, bounded fields enter the archive', () {
    final observation = CgmSensorVariant(
      protocolFamily: 'synthetic-family',
      source: CgmSensorVariantSource.deviceInformation,
      model: 'M\nX',
      variantCode: 'x' * 129,
      region: ' ',
      hardwareRevision: 'X\u0085Y',
      firmwareRevision: 'v1.2.03 beta',
    );
    expect(observation.toJson(), {
      'protocolFamily': 'synthetic-family',
      'source': 'deviceInformation',
      'firmwareRevision': 'v1.2.03 beta',
    });
    final restored = CgmSensorVariant.fromJson({
      ...observation.toJson(),
      'deviceId': 'synthetic-only',
      'authority': true,
    });
    expect(restored.toJson(), observation.toJson());
    expect(observation.toString(), 'CgmSensorVariant(data: <redacted>)');
  });

  test('session updates preserve, replace and explicitly clear timing', () {
    const legacy = CgmSessionInfo();
    expect(legacy.expectedLifetimeMinutes, isNull);
    expect(legacy.sampleIntervalMinutes, isNull);
    expect(legacy.warmupMinutes, 60);
    final configured = legacy.copyWith(
      expectedLifetimeMinutes: 14 * 24 * 60,
      sampleIntervalMinutes: 5,
      warmupMinutes: 30,
      sensorVariant: variant,
    );
    final elapsed = configured.copyWith(elapsedMinutes: 123);
    expect(elapsed.expectedLifetimeMinutes, 14 * 24 * 60);
    expect(elapsed.sampleIntervalMinutes, 5);
    expect(elapsed.warmupMinutes, 30);
    final cleared = elapsed.copyWith(
      clearExpectedLifetimeMinutes: true,
      clearSampleIntervalMinutes: true,
    );
    expect(cleared.expectedLifetimeMinutes, isNull);
    expect(cleared.sampleIntervalMinutes, isNull);
    expect(cleared.warmupMinutes, 30);
    expect(cleared.sensorVariant, same(variant));
  });

  test('unusable durations remain unknown even with assertions disabled', () {
    for (final value in [-1, 0, 9007199254740991]) {
      final invalid = CgmSessionInfo(
        expectedLifetimeMinutes: value,
        sampleIntervalMinutes: value,
      );
      expect(invalid.expectedLifetimeMinutes, isNull);
      expect(invalid.sampleIntervalMinutes, isNull);
      const valid = CgmSessionInfo(
        expectedLifetimeMinutes: 1440,
        sampleIntervalMinutes: 5,
      );
      final changed = valid.copyWith(
        expectedLifetimeMinutes: value,
        sampleIntervalMinutes: value,
      );
      expect(changed.expectedLifetimeMinutes, isNull);
      expect(changed.sampleIntervalMinutes, isNull);
    }
  });

  group('driver compatibility profiles', () {
    const profile = CgmSensorProfile(
      protocolFamily: 'synthetic-family',
      source: CgmSensorVariantSource.deviceInformation,
      model: 'Synthetic model',
      softwareRevision: 'release-A/02',
      value: 'supported',
    );

    test('selects a unique configuration using exact independent fields', () {
      const regional = CgmSensorProfile(
        protocolFamily: 'synthetic-family',
        source: CgmSensorVariantSource.deviceInformation,
        model: 'Synthetic model',
        region: 'region-a',
        value: 'specific',
      );
      expect(matchCgmSensorProfile(variant, [regional, profile]), 'supported');
      expect(matchCgmSensorProfile(variant, [regional]), isNull);
      expect(matchCgmSensorProfile(null, [profile]), isNull);
      expect(
        matchCgmSensorProfile(variant, <CgmSensorProfile<String>>[]),
        isNull,
      );
    });

    test(
      'an archive may describe a previous session but cannot select a profile',
      () {
        final stored = CgmSensorVariant.fromJson({
          ...variant.toJson(),
          'restored': false,
          'live': true,
          'verified': true,
        });
        expect(stored.toJson(), variant.toJson());
        expect(stored.source, variant.source);
        expect(matchCgmSensorProfile(stored, [profile]), isNull);
        expect(matchCgmSensorProfile(variant, [profile]), 'supported');
      },
    );

    test(
      'neither profile order nor specificity resolves overlapping policies',
      () {
        const overlapping = CgmSensorProfile(
          protocolFamily: 'synthetic-family',
          source: CgmSensorVariantSource.deviceInformation,
          model: 'Synthetic model',
          value: 'another',
        );
        for (final candidates in [
          [profile, overlapping],
          [overlapping, profile],
          [profile, profile],
        ]) {
          expect(matchCgmSensorProfile(variant, candidates), isNull);
        }
      },
    );

    test(
      'the same model with another source, family or revision is unverified',
      () {
        for (final candidate in const [
          CgmSensorVariant(
            protocolFamily: 'synthetic-family',
            source: CgmSensorVariantSource.nfcPatchInfo,
            model: 'Synthetic model',
            softwareRevision: 'release-A/02',
          ),
          CgmSensorVariant(
            protocolFamily: 'synthetic-family',
            source: CgmSensorVariantSource.deviceInformation,
            model: 'Synthetic model',
            firmwareRevision: 'release-A/02',
          ),
          CgmSensorVariant(
            protocolFamily: 'synthetic-family',
            source: CgmSensorVariantSource.deviceInformation,
            model: 'Synthetic model',
            softwareRevision: 'release-A/2',
          ),
          CgmSensorVariant(
            protocolFamily: 'synthetic-family',
            source: CgmSensorVariantSource.deviceInformation,
            model: 'Synthetic model',
            softwareRevision: 'release-a/02',
          ),
          CgmSensorVariant(
            protocolFamily: 'other-family',
            source: CgmSensorVariantSource.deviceInformation,
            model: 'Synthetic model',
            softwareRevision: 'release-A/02',
          ),
        ]) {
          expect(matchCgmSensorProfile(candidate, [profile]), isNull);
        }
      },
    );

    test('family-only rules, unknown sources and invalid constraints fail', () {
      for (final bad in <String?>[
        null,
        '',
        ' ',
        'unknown',
        'a\nb',
        'x' * 129,
      ]) {
        final candidate = CgmSensorVariant(
          protocolFamily: 'synthetic-family',
          source: CgmSensorVariantSource.deviceInformation,
          model: bad,
        );
        final rule = CgmSensorProfile(
          protocolFamily: 'synthetic-family',
          source: CgmSensorVariantSource.deviceInformation,
          model: bad,
          value: 'unsupported',
        );
        expect(matchCgmSensorProfile(candidate, [rule]), isNull);
      }
      const unknown = CgmSensorVariant(
        protocolFamily: 'synthetic-family',
        source: CgmSensorVariantSource.unknown,
        model: 'Synthetic model',
      );
      const rule = CgmSensorProfile(
        protocolFamily: 'synthetic-family',
        source: CgmSensorVariantSource.unknown,
        model: 'Synthetic model',
        value: 'unsupported',
      );
      expect(matchCgmSensorProfile(unknown, [rule]), isNull);
    });

    test('each constrained NFC variant field must be known and exact', () {
      const rule = CgmSensorProfile(
        protocolFamily: 'synthetic-family',
        source: CgmSensorVariantSource.nfcPatchInfo,
        variantCode: 'V',
        region: 'R',
        hardwareRevision: 'H',
        firmwareRevision: 'F',
        securityGeneration: 'G',
        value: Duration(minutes: 5),
      );
      CgmSensorVariant observed({
        String? code = 'V',
        String? market = 'R',
        String? hardware = 'H',
        String? firmware = 'F',
        String? generation = 'G',
      }) => CgmSensorVariant(
        protocolFamily: 'synthetic-family',
        source: CgmSensorVariantSource.nfcPatchInfo,
        variantCode: code,
        region: market,
        hardwareRevision: hardware,
        firmwareRevision: firmware,
        securityGeneration: generation,
      );

      expect(
        matchCgmSensorProfile(observed(), [rule]),
        const Duration(minutes: 5),
      );
      for (final difference in [null, 'other']) {
        for (final candidate in [
          observed(code: difference),
          observed(market: difference),
          observed(hardware: difference),
          observed(firmware: difference),
          observed(generation: difference),
        ]) {
          expect(matchCgmSensorProfile(candidate, [rule]), isNull);
        }
      }
    });
  });
}
