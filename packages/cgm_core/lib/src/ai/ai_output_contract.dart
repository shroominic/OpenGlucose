import 'dart:convert';

import '../cgm_models.dart';
import 'ai_provider.dart';
import 'glucose_summary.dart';

/// Only these local statistics can appear in a generated summary.
enum AiSummaryMetric {
  average('Average glucose'),
  range('Lowest to highest'),
  spread('Standard deviation'),
  inRange('Readings in range');

  const AiSummaryMetric(this.label);

  /// The canonical label for storage. User interfaces localize by enum.
  final String label;
}

/// The provider ranks statistics. It cannot supply a number, unit or prose.
/// A bare array also avoids ambiguous duplicate object keys in JSON parsers.
abstract final class AiOutputContract {
  static const instructions =
      'Choose the two or three most informative statistics to highlight. '
      'Return ONLY a JSON array of distinct strings from '
      '["average","range","spread","inRange"]. '
      'Use range for lowest to highest and spread for standard deviation. '
      'No prose, numbers, explanations or markdown. '
      'No medical advice, diagnosis, treatment, dosing or emergency guidance.';

  static Map<AiSummaryMetric, String> evidence(GlucoseSummary summary) {
    final unit = summary.unit.label;
    String fixed(double? value, int digits) {
      if (value == null || !value.isFinite) {
        throw const AiGenerationException('Incomplete summary evidence.');
      }
      return value.toStringAsFixed(digits);
    }

    final precision = summary.unit == GlucoseUnit.mmolL ? 1 : 0;
    return {
      AiSummaryMetric.average: '${fixed(summary.average, precision)} $unit',
      AiSummaryMetric.range:
          '${fixed(summary.minimum, precision)}–${fixed(summary.maximum, precision)} $unit',
      AiSummaryMetric.spread: '${fixed(summary.standardDeviation, 1)} $unit',
      AiSummaryMetric.inRange: '${fixed(summary.timeInRangePercent, 1)}%',
    };
  }

  static Map<AiSummaryMetric, String> validate(
    String completion,
    Map<AiSummaryMetric, String> evidence,
  ) {
    const invalid = AiGenerationException('Invalid summary selection.');
    if (completion.length > 256) throw invalid;
    final Object? selection;
    try {
      selection = jsonDecode(completion);
    } on FormatException {
      throw invalid;
    }
    if (selection is! List || selection.length < 2 || selection.length > 3) {
      throw invalid;
    }
    final highlights = <AiSummaryMetric, String>{};
    final metrics = AiSummaryMetric.values.asNameMap();
    for (final id in selection) {
      final metric = metrics[id];
      if (metric == null || highlights.containsKey(metric)) throw invalid;
      final value = evidence[metric];
      if (value == null) throw invalid;
      highlights[metric] = value;
    }
    return Map.unmodifiable(highlights);
  }
}
