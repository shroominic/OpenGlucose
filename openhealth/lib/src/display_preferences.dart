import 'package:cgm_core/cgm_core.dart';
import 'package:cgm_signal/cgm_signal.dart' show SignalCleanup;

enum ChartStyle { line, dots, candles }

class DisplayPreferences {
  const DisplayPreferences({
    this.unit = GlucoseUnit.mgdl,
    this.chartStyle = ChartStyle.line,
    this.calibrationScale = 1.0,
    this.calibrationOffset = 0.0,
    this.cropFirstSamples = 0,
    this.signalCleanup = SignalCleanup.off,
    this.targetLowMgdl = defaultTargetLowMgdl,
    this.targetHighMgdl = defaultTargetHighMgdl,
  }) : assert(targetLowMgdl > 0, 'Target low must be positive.'),
       assert(
         targetHighMgdl > targetLowMgdl,
         'Target high must be greater than target low.',
       );

  static const double defaultTargetLowMgdl = 70;
  static const double defaultTargetHighMgdl = 120;

  final GlucoseUnit unit;
  final ChartStyle chartStyle;
  final double calibrationScale;
  final double calibrationOffset;
  final int cropFirstSamples;

  /// Changes only the drawn line or dots. Readings, statistics, exports and
  /// live displays always use the original values.
  final SignalCleanup signalCleanup;
  final double targetLowMgdl;
  final double targetHighMgdl;

  bool get adjusted => calibrationScale != 1 || calibrationOffset != 0;

  // Give close limits an extra decimal when rounding would otherwise show
  // two identical labels (e.g. 70 and 71 mg/dL both round to 3.9 mmol/L).
  String formatReferenceValue(double displayValue) {
    final low = unit.convertFromMgdl(targetLowMgdl);
    final high = unit.convertFromMgdl(targetHighMgdl);
    var digits = unit == GlucoseUnit.mgdl ? 0 : 1;
    while (digits < 4 &&
        (low.toStringAsFixed(digits) == high.toStringAsFixed(digits) ||
            double.parse(low.toStringAsFixed(digits)) == 0)) {
      digits++;
    }
    // Retain exact fractional edits in the input unit. Recurring conversions
    // (for example 70 / 18) still use the usual unit precision.
    for (var precision = digits; precision <= 2; precision++) {
      final label = displayValue.toStringAsFixed(precision);
      if ((double.parse(label) - displayValue).abs() < 1e-9) return label;
    }
    return displayValue.toStringAsFixed(digits);
  }

  String get targetLowLabel =>
      formatReferenceValue(unit.convertFromMgdl(targetLowMgdl));
  String get targetHighLabel =>
      formatReferenceValue(unit.convertFromMgdl(targetHighMgdl));
  String get targetLabel => '$targetLowLabel–$targetHighLabel';

  GlucoseRangeBounds get targetRange =>
      GlucoseRangeBounds(lowMgdl: targetLowMgdl, highMgdl: targetHighMgdl);

  double calibrate(double valueMgdl) {
    return (valueMgdl * calibrationScale) + calibrationOffset;
  }

  String formatDisplayValue(double displayValue) =>
      displayValue.toStringAsFixed(unit == GlucoseUnit.mgdl ? 0 : 1);

  DisplayPreferences copyWith({
    GlucoseUnit? unit,
    ChartStyle? chartStyle,
    double? calibrationScale,
    double? calibrationOffset,
    int? cropFirstSamples,
    SignalCleanup? signalCleanup,
    double? targetLowMgdl,
    double? targetHighMgdl,
  }) {
    return DisplayPreferences(
      unit: unit ?? this.unit,
      chartStyle: chartStyle ?? this.chartStyle,
      calibrationScale: calibrationScale ?? this.calibrationScale,
      calibrationOffset: calibrationOffset ?? this.calibrationOffset,
      cropFirstSamples: cropFirstSamples ?? this.cropFirstSamples,
      signalCleanup: signalCleanup ?? this.signalCleanup,
      targetLowMgdl: targetLowMgdl ?? this.targetLowMgdl,
      targetHighMgdl: targetHighMgdl ?? this.targetHighMgdl,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'unit': unit.name,
    'chartStyle': chartStyle.name,
    'calibrationScale': calibrationScale,
    'calibrationOffset': calibrationOffset,
    'cropFirstSamples': cropFirstSamples,
    'signalCleanup': signalCleanup.name,
    'targetLowMgdl': targetLowMgdl,
    'targetHighMgdl': targetHighMgdl,
  };

  factory DisplayPreferences.fromJson(Map<String, Object?> json) {
    double bound(Object? value, double fallback) => switch (value) {
      null => fallback,
      num() => value.toDouble(),
      _ => double.nan,
    };

    final candidateLow = bound(json['targetLowMgdl'], defaultTargetLowMgdl);
    final candidateHigh = bound(json['targetHighMgdl'], defaultTargetHighMgdl);
    final validRange =
        candidateLow.isFinite &&
        candidateHigh.isFinite &&
        candidateLow > 0 &&
        candidateHigh > candidateLow;
    return DisplayPreferences(
      unit: switch (json['unit']) {
        final String value when value.isNotEmpty => GlucoseUnit.values.byName(
          value,
        ),
        _ => GlucoseUnit.mgdl,
      },
      chartStyle: switch (json['chartStyle']) {
        final String value when value.isNotEmpty => ChartStyle.values.byName(
          value,
        ),
        _ => ChartStyle.line,
      },
      calibrationScale: (json['calibrationScale'] as num?)?.toDouble() ?? 1.0,
      calibrationOffset: (json['calibrationOffset'] as num?)?.toDouble() ?? 0.0,
      cropFirstSamples: (json['cropFirstSamples'] as num?)?.toInt() ?? 0,
      // An unknown choice from another version shows the original trace.
      signalCleanup:
          SignalCleanup.values.asNameMap()[json['signalCleanup']] ??
          SignalCleanup.off,
      targetLowMgdl: validRange ? candidateLow : defaultTargetLowMgdl,
      targetHighMgdl: validRange ? candidateHigh : defaultTargetHighMgdl,
    );
  }
}

extension CgmReadingPresentation on CgmReading {
  /// Keep diagnostic records and invalid values off the glucose display.
  /// Provisional values may be inspected on the trace, never as current.
  bool isChartReading(DisplayPreferences preferences) {
    if (source == CgmRecordSource.raw ||
        source == CgmRecordSource.calibration ||
        !valueMgdl.isFinite ||
        valueMgdl <= 0) {
      return false;
    }
    final value = displayValue(preferences);
    return value.isFinite && value > 0;
  }

  double displayValue(DisplayPreferences preferences) {
    return preferences.unit.convertFromMgdl(preferences.calibrate(valueMgdl));
  }
}
