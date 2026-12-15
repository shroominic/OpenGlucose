/// Where a driver obtained a sensor description.
enum CgmSensorVariantSource { unknown, deviceInformation, nfcPatchInfo }

/// Describes a sensor model without identifying an individual sensor.
///
/// Construct this from a fresh device observation after the driver checks its
/// source. Leave unavailable fields null. In particular, never infer a market
/// from a phone locale, serial number or unverified product name. Keep serials,
/// addresses, keys and raw packets out of these fields.
final class CgmSensorVariant {
  const CgmSensorVariant({
    required this.protocolFamily,
    required this.source,
    this.model,
    this.variantCode,
    this.region,
    this.hardwareRevision,
    this.firmwareRevision,
    this.softwareRevision,
    this.securityGeneration,
  }) : _restored = false;

  /// Restore descriptive data for display. The original source survives the
  /// round trip, but a stored record cannot qualify as a fresh observation.
  CgmSensorVariant.fromJson(Map<String, Object?> json)
    : _restored = true,
      protocolFamily = _text(json['protocolFamily']) ?? 'unknown',
      source = CgmSensorVariantSource.values.firstWhere(
        (value) => value.name == json['source'],
        orElse: () => CgmSensorVariantSource.unknown,
      ),
      model = _text(json['model']),
      variantCode = _text(json['variantCode']),
      region = _text(json['region']),
      hardwareRevision = _text(json['hardwareRevision']),
      firmwareRevision = _text(json['firmwareRevision']),
      softwareRevision = _text(json['softwareRevision']),
      securityGeneration = _text(json['securityGeneration']);

  // Never take this flag from the serialized data.
  final bool _restored;
  final String protocolFamily;
  final CgmSensorVariantSource source;
  final String? model;

  /// A non-unique model discriminator shared by a class of sensors.
  final String? variantCode;
  final String? region;
  final String? hardwareRevision;
  final String? firmwareRevision;
  final String? softwareRevision;
  final String? securityGeneration;

  Map<String, Object?> toJson() => <String, Object?>{
    'protocolFamily': _text(protocolFamily) ?? 'unknown',
    'source': source.name,
    'model': ?_text(model),
    'variantCode': ?_text(variantCode),
    'region': ?_text(region),
    'hardwareRevision': ?_text(hardwareRevision),
    'firmwareRevision': ?_text(firmwareRevision),
    'softwareRevision': ?_text(softwareRevision),
    'securityGeneration': ?_text(securityGeneration),
  };

  @override
  String toString() => 'CgmSensorVariant(data: <redacted>)';
}

final _controlCharacters = RegExp(r'[\x00-\x1f\x7f-\x9f]');

String? _text(Object? value) {
  if (value is! String ||
      value.length > 128 ||
      _controlCharacters.hasMatch(value)) {
    return null;
  }
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

/// The exact observations required for a reviewed driver configuration.
///
/// Specify the protocol family, observation source and at least one of
/// [model] or [variantCode]. An omitted constraint accepts any observation of
/// that field. A specified constraint always requires a known matching value.
/// Firmware, hardware and software revisions are independent opaque strings.
final class CgmSensorProfile<T extends Object> {
  const CgmSensorProfile({
    required this.protocolFamily,
    required this.source,
    required this.value,
    this.model,
    this.variantCode,
    this.region,
    this.hardwareRevision,
    this.firmwareRevision,
    this.softwareRevision,
    this.securityGeneration,
  });

  final String protocolFamily;
  final CgmSensorVariantSource source;
  final T value;
  final String? model;
  final String? variantCode;
  final String? region;
  final String? hardwareRevision;
  final String? firmwareRevision;
  final String? softwareRevision;
  final String? securityGeneration;

  bool _matches(CgmSensorVariant observed) {
    bool matches(String? requiredValue, String? actual) =>
        requiredValue == null ||
        (requiredValue == actual &&
            _text(requiredValue) == requiredValue &&
            requiredValue.toLowerCase() != 'unknown');

    return source != CgmSensorVariantSource.unknown &&
        source == observed.source &&
        (model != null || variantCode != null) &&
        matches(protocolFamily, observed.protocolFamily) &&
        matches(model, observed.model) &&
        matches(variantCode, observed.variantCode) &&
        matches(region, observed.region) &&
        matches(hardwareRevision, observed.hardwareRevision) &&
        matches(firmwareRevision, observed.firmwareRevision) &&
        matches(softwareRevision, observed.softwareRevision) &&
        matches(securityGeneration, observed.securityGeneration);
  }
}

/// Returns the unique matching configuration, or null for unknown, restored
/// or ambiguous observations. Profile order never decides a match.
///
/// Drivers must supply evidence from the current connection or setup and
/// independently enforce authentication, decoder and operation policies.
T? matchCgmSensorProfile<T extends Object>(
  CgmSensorVariant? observed,
  Iterable<CgmSensorProfile<T>> profiles,
) {
  if (observed == null || observed._restored) return null;
  T? match;
  for (final profile in profiles) {
    if (!profile._matches(observed)) continue;
    if (match != null) return null;
    match = profile.value;
  }
  return match;
}
