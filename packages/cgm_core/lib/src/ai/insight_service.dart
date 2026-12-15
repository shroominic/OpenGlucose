import '../ai_insight.dart';
import '../cgm_models.dart';
import '../glucose_analytics.dart';
import '../health_event.dart';
import '../health_repository.dart';
import 'ai_disclaimer.dart';
import 'ai_output_contract.dart';
import 'ai_provider.dart';
import 'glucose_summary.dart';

/// Canonical local values for an immediate localized view. Previously stored
/// insight bodies are never parsed as verified evidence.
typedef AiSummaryResult = ({
  AiInsight insight,
  int readingCount,
  GlucoseRangeBounds bounds,
  GlucoseUnit unit,
  Map<AiSummaryMetric, String> highlights,
});

/// Generates AI insights from the user's *local* health data and persists them.
///
/// Flow:
/// 1. Read journal [HealthEvent]s for the window from the [HealthRepository]
///    (glucose readings are passed in by the caller, which owns reading
///    history).
/// 2. Reduce both to a privacy-conscious [GlucoseSummary] — aggregate stats,
///    not raw per-minute dumps.
/// 3. Build a guard-railed prompt (wellness framing baked in) and call the
///    injected [AiProvider].
/// 4. Validate the metric selection and persist only local evidence as an
///    [AiInsight] tagged with the wellness disclaimer and model ID.
///
/// Errors are surfaced as [AiGenerationException] but never crash the app: the
/// caller decides how to present a failure. When the provider is disabled, the
/// service short-circuits without any I/O.
class InsightService {
  InsightService({
    required HealthRepository repository,
    required AiProvider provider,
    String Function()? idFactory,
    DateTime Function()? clock,
    bool Function()? isAuthorized,
  }) : _repository = repository,
       _provider = provider,
       _isAuthorized = isAuthorized,
       _idFactory = idFactory ?? _defaultIdFactory,
       _clock = clock ?? DateTime.now;

  final HealthRepository _repository;
  final AiProvider _provider;
  final bool Function()? _isAuthorized;
  final String Function() _idFactory;
  final DateTime Function() _clock;

  /// Whether the underlying provider is configured to generate.
  bool get isEnabled => _provider.isEnabled;

  /// Generates a single summary insight over `[windowStart, windowEnd)` from
  /// the supplied [readings] plus the journal events in that window, persists
  /// it, and returns it.
  ///
  /// Returns `null` when AI is disabled. Throws [AiGenerationException] on a
  /// generation/network failure (the caller is expected to catch and surface
  /// it gracefully).
  Future<AiInsight?> generateSummaryInsight({
    required List<CgmReading> readings,
    required DateTime windowStart,
    required DateTime windowEnd,
    GlucoseUnit unit = GlucoseUnit.mgdl,
    AiInsightCategory category = AiInsightCategory.summary,
  }) async {
    final result = await generateVerifiedSummary(
      readings: readings,
      windowStart: windowStart,
      windowEnd: windowEnd,
      unit: unit,
      category: category,
    );
    return result?.insight;
  }

  /// Like [generateSummaryInsight], with the underlying metric selections
  /// for localization. Accepted completions are JSON arrays of two or three
  /// distinct [AiSummaryMetric] names. Unverified prose is never saved.
  Future<AiSummaryResult?> generateVerifiedSummary({
    required List<CgmReading> readings,
    required DateTime windowStart,
    required DateTime windowEnd,
    GlucoseUnit unit = GlucoseUnit.mgdl,
    GlucoseRangeBounds bounds = GlucoseRangeBounds.standard,
    AiInsightCategory category = AiInsightCategory.summary,
  }) async {
    if (!_provider.isEnabled) return null;
    _checkAuthorization();
    if (!bounds.lowMgdl.isFinite ||
        !bounds.highMgdl.isFinite ||
        bounds.lowMgdl <= 0 ||
        bounds.highMgdl <= bounds.lowMgdl) {
      throw const AiGenerationException('Invalid reference range.');
    }
    final windowReadings = GlucoseSummary.eligibleReadings(
      readings,
      windowStart: windowStart,
      windowEnd: windowEnd,
    );

    final windowDuration = windowEnd.difference(windowStart);
    final coverageTimeframe = windowDuration <= const Duration(days: 1)
        ? AnalyticsTimeframe.last24h
        : windowDuration <= const Duration(days: 7)
        ? AnalyticsTimeframe.last7d
        : AnalyticsTimeframe.last14d;
    final coverage = GlucoseAnalytics.assessCoverage(
      windowReadings,
      coverageTimeframe,
      now: windowEnd,
    );
    if (!coverage.isSufficient) {
      throw const AiGenerationException(
        'Not enough glucose data in this window to generate an insight.',
      );
    }

    final events = await _repository.queryEvents(
      window: TimeWindow(start: windowStart, end: windowEnd),
      types: const {
        HealthEventType.meal,
        HealthEventType.exercise,
        HealthEventType.note,
      },
    );
    _checkAuthorization();
    final summary = GlucoseSummary.fromData(
      windowStart: windowStart,
      windowEnd: windowEnd,
      readings: windowReadings,
      events: events,
      unit: unit,
      targetLowMgdl: bounds.lowMgdl,
      targetHighMgdl: bounds.highMgdl,
    );
    final evidence = AiOutputContract.evidence(summary);
    final request = AiRequest(
      model: _provider.modelId ?? 'gpt-4o-mini',
      messages: buildMessages(summary),
      maxTokens: 96,
      temperature: 0,
    );

    final String response;
    try {
      response = await _provider.generate(request);
    } catch (_) {
      throw const AiGenerationException('AI request failed.');
    }
    _checkAuthorization();
    final highlights = AiOutputContract.validate(response, evidence);
    final body = highlights.entries
        .map((entry) => '${entry.key.label}: ${entry.value}')
        .join('\n');

    final insight = AiInsight(
      id: _idFactory(),
      createdAt: _clock(),
      category: category,
      title: _titleFor(category, summary),
      body:
          'Reference range: ${GlucoseSummary.referenceLabel(bounds)}\n'
          '$body\n\n${AiDisclaimer.short}',
      windowStart: windowStart,
      windowEnd: windowEnd,
      model: _provider.modelId,
      tags: const <String>[
        AiDisclaimer.tag,
        'ai-generated',
        'summary-selection-v1',
      ],
    );

    await _repository.upsertInsight(insight);
    return (
      insight: insight,
      readingCount: summary.readingCount,
      bounds: bounds,
      unit: unit,
      highlights: highlights,
    );
  }

  void _checkAuthorization() {
    if (_isAuthorized?.call() == false) {
      throw const AiGenerationException('AI settings changed.');
    }
  }

  /// Builds the guard-railed message list for a summary [summary].
  ///
  /// Exposed for unit testing of prompt construction. The system message bakes
  /// in the wellness guardrail; the user message carries only aggregate stats.
  static List<AiMessage> buildMessages(GlucoseSummary summary) {
    return <AiMessage>[
      const AiMessage.system(AiDisclaimer.summaryGuardrail),
      AiMessage.user(buildPrompt(summary)),
    ];
  }

  /// Renders the privacy-conscious user prompt from a [summary].
  ///
  /// Only aggregate statistics and manual event totals are included — never raw
  /// readings or free-text note bodies — so the minimum necessary data leaves
  /// the device on a BYO-key call.
  static String buildPrompt(GlucoseSummary summary) {
    String fmt(double? value, {int digits = 0}) {
      if (value == null) return 'n/a';
      if (!value.isFinite) {
        throw const AiGenerationException('Invalid summary evidence.');
      }
      return value.toStringAsFixed(digits);
    }

    final unit = summary.unit.label;
    final precision = summary.unit == GlucoseUnit.mmolL ? 1 : 0;
    final hours = summary.windowEnd.difference(summary.windowStart).inHours;

    final buffer = StringBuffer()
      ..writeln('Window: about $hours hours, ${summary.readingCount} readings.')
      ..writeln(
        'Average glucose: ${fmt(summary.average, digits: precision)} $unit',
      )
      ..writeln(
        'Range: ${fmt(summary.minimum, digits: precision)}–${fmt(summary.maximum, digits: precision)} $unit',
      )
      ..writeln(
        'Variability (SD): ${fmt(summary.standardDeviation, digits: 1)} $unit',
      )
      ..writeln(
        'Readings in ${GlucoseSummary.referenceLabel(summary.bounds)} range: '
        '${fmt(summary.timeInRangePercent, digits: 1)}% '
        '(below ${fmt(summary.timeBelowRangePercent, digits: 1)}%, '
        'above ${fmt(summary.timeAboveRangePercent, digits: 1)}%)',
      )
      ..writeln(
        'Logged events: ${summary.mealCount} meals, '
        '${summary.exerciseCount} workouts, ${summary.noteCount} notes'
        '${summary.totalCarbsGrams == null ? '' : ', ${fmt(summary.totalCarbsGrams)}g carbs total'}.',
      )
      ..writeln(AiOutputContract.instructions);
    return buffer.toString();
  }

  static String _titleFor(AiInsightCategory category, GlucoseSummary summary) {
    return switch (category) {
      AiInsightCategory.summary => 'Glucose summary',
      AiInsightCategory.pattern => 'Pattern observation',
      AiInsightCategory.recommendation => 'Self-experiment idea',
      AiInsightCategory.anomaly => 'Flagged observation',
      AiInsightCategory.custom => 'AI insight',
    };
  }

  static String _defaultIdFactory() =>
      'insight-${DateTime.now().microsecondsSinceEpoch}';
}
