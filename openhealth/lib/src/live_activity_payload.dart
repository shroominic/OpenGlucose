import 'package:cgm_core/cgm_core.dart';

import 'app_language_controller.dart';
import 'display_preferences.dart';
import 'session_presentation.dart';

const liveSurfaceBrandName = 'OpenGlucose';
const liveReadingFreshness = Duration(minutes: 10);

/// A display candidate still needs a session, time and freshness check.
bool isConfirmedGlucose(CgmReading reading) =>
    !reading.isDisplayProvisional &&
    reading.source != CgmRecordSource.raw &&
    reading.source != CgmRecordSource.calibration &&
    reading.valueMgdl.isFinite &&
    reading.valueMgdl > 0;

/// One current-reading policy for the dashboard and native live surfaces.
/// The sensor minute survives a device-clock correction during reconnect.
DateTime? currentReadingDeadline({
  required CgmSessionSnapshot snapshot,
  required CgmReading reading,
  required DisplayPreferences preferences,
  required DateTime now,
  int? restoredThroughMinute,
  DateTime? restoredThroughTime,
}) {
  final recordedAt = reading.recordedAt;
  if (recordedAt == null ||
      recordedAt.isAfter(now) ||
      snapshot.stage != CgmSyncStage.ready ||
      snapshot.lastError != null ||
      snapshot.health.error ||
      snapshot.health.malfunction ||
      snapshot.health.signalLost ||
      !isConfirmedGlucose(reading)) {
    return null;
  }
  if (restoredThroughMinute != null) {
    final minute = reading.sensorMinute;
    if (minute == null || minute <= restoredThroughMinute) return null;
  } else if (restoredThroughTime != null &&
      !recordedAt.isAfter(restoredThroughTime)) {
    return null;
  }
  final lifecycle = computeSensorLifecycle(
    snapshot,
    latestReading: reading,
    now: now,
  );
  if (lifecycle.isExpired ||
      computeWarmupStatus(snapshot, latestReading: reading, now: now) != null ||
      readingsAfterWarmup(
        [reading],
        sessionStart: snapshot.sessionInfo.sessionStart,
        warmupMinutes: snapshot.sessionInfo.warmupMinutes,
      ).isEmpty) {
    return null;
  }
  var deadline = recordedAt.add(liveReadingFreshness);
  final sensorEnd = lifecycle.endsAt;
  if (sensorEnd != null && sensorEnd.isBefore(deadline)) deadline = sensorEnd;
  final value = reading.displayValue(preferences);
  return deadline.isAfter(now) && value.isFinite && value > 0 ? deadline : null;
}

class LiveActivityPayload {
  const LiveActivityPayload({
    required this.sensorName,
    required this.stageCode,
    required this.stageLabel,
    required this.valueText,
    required this.unitText,
    required this.lastReadingText,
    required this.lifeText,
    required this.detailText,
    required this.trendSymbol,
    required this.deltaText,
    required this.isStale,
    this.languageCode = 'en',
    this.isWarmup = false,
    this.recordedAtIso8601,
  });

  /// Legacy platform-contract key. Production builders store the app brand,
  /// never the connected sensor identity, in this display-only field.
  final String sensorName;
  final String stageCode;
  final String stageLabel;
  final String valueText;
  final String unitText;
  final String lastReadingText;
  final String lifeText;
  final String detailText;
  final String trendSymbol;
  final String deltaText;
  final bool isStale;

  /// Explicit app-language override for native surfaces (`en` or `zh`).
  final String languageCode;

  /// Semantic state. Native redaction must never infer this from translated
  /// labels such as "Warmup".
  final bool isWarmup;
  final String? recordedAtIso8601;

  Map<String, Object> toMap() => <String, Object>{
    'sensorName': sensorName,
    'stageCode': stageCode,
    'stageLabel': stageLabel,
    'valueText': valueText,
    'unitText': unitText,
    'lastReadingText': lastReadingText,
    'lifeText': lifeText,
    'detailText': detailText,
    'trendSymbol': trendSymbol,
    'deltaText': deltaText,
    'isStale': isStale,
    'languageCode': languageCode,
    'isWarmup': isWarmup,
    'recordedAtIso8601': ?recordedAtIso8601,
  };
}

bool shouldPublishLiveActivity({
  required CgmSessionSnapshot snapshot,
  required CgmReading? latestReading,
  DateTime? now,
}) {
  final effectiveNow = now ?? DateTime.now();
  final lifecycle = computeSensorLifecycle(
    snapshot,
    latestReading: latestReading,
    now: effectiveNow,
  );
  if (lifecycle.isExpired) return false;
  if (lifecycle.isWarmingUp) {
    return true;
  }
  return latestReading != null &&
      currentReadingDeadline(
            snapshot: snapshot,
            reading: latestReading,
            preferences: const DisplayPreferences(),
            now: effectiveNow,
          ) !=
          null;
}

/// The dashboard and live surfaces must use the same endpoint and freshness.
/// A sample preview has no session, but still needs two confirmed points.
GlucoseTrendSummary currentGlucoseTrend({
  required CgmSessionSnapshot? snapshot,
  required List<CgmReading> history,
  required CgmReading? latest,
  required DisplayPreferences preferences,
  required DateTime now,
}) {
  const none = GlucoseTrendSummary();
  if (history.length < 2 || latest == null || !isConfirmedGlucose(latest)) {
    return none;
  }
  final end = history.last;
  final previous = history[history.length - 2];
  final at = end.recordedAt;
  final before = previous.recordedAt;
  if (at == null ||
      before == null ||
      !at.isAfter(before) ||
      at.difference(before) > const Duration(minutes: 5) ||
      latest.recordedAt?.isAtSameMomentAs(at) != true ||
      latest.sensorMinute != end.sensorMinute ||
      latest.valueMgdl != end.valueMgdl) {
    return none;
  }
  for (final reading in [previous, end]) {
    if (snapshot == null) {
      final age = now.difference(reading.recordedAt!);
      if (age.isNegative ||
          age >= liveReadingFreshness ||
          !isConfirmedGlucose(reading) ||
          !reading.isChartReading(preferences)) {
        return none;
      }
      continue;
    }
    if (currentReadingDeadline(
          snapshot: snapshot,
          reading: reading,
          preferences: preferences,
          now: now,
        ) ==
        null) {
      return none;
    }
  }
  return glucoseTrendSummary(history, preferences);
}

LiveActivityPayload buildLiveActivityPayload({
  required CgmSessionSnapshot snapshot,
  required CgmReading? latestReading,
  required DisplayPreferences preferences,
  AppLanguage language = AppLanguage.english,
  DateTime? now,
}) {
  final effectiveNow = now ?? DateTime.now();
  final warmup = computeWarmupStatus(
    snapshot,
    latestReading: latestReading,
    now: effectiveNow,
  );
  if (warmup != null) {
    return LiveActivityPayload(
      sensorName: liveSurfaceBrandName,
      stageCode: 'progress',
      stageLabel: warmupStageLabel(warmup, language: language).toUpperCase(),
      valueText: warmupBigValueText(warmup),
      unitText: warmup.phase == WarmupPhase.warming
          ? warmupUnitText(warmup, language: language)
          : '',
      lastReadingText: '--',
      lifeText: sensorLifeText(
        snapshot,
        now: effectiveNow,
        language: language,
      ),
      detailText: warmupSubtext(warmup, language: language),
      trendSymbol: '',
      deltaText: '',
      isStale: false,
      languageCode: language.nativePayloadCode,
      isWarmup: warmup.phase == WarmupPhase.warming,
    );
  }
  // An advertisement alone cannot establish a current confirmed reading.
  final eligible =
      latestReading != null &&
      currentReadingDeadline(
            snapshot: snapshot,
            reading: latestReading,
            preferences: preferences,
            now: effectiveNow,
          ) !=
          null;
  final current = eligible ? latestReading : null;
  final displayedValue = current?.displayValue(preferences);
  final valueText = displayedValue == null
      ? '--'
      : preferences.formatDisplayValue(displayedValue);
  final readingTime = readingTimeText(
    current,
    now: effectiveNow,
    language: language,
  );
  final displayRecordedAt = current?.recordedAt;
  final trend = currentGlucoseTrend(
    snapshot: snapshot,
    history: snapshot.history,
    latest: current,
    preferences: preferences,
    now: effectiveNow,
  );
  final stageCode = stageCodeForSnapshot(snapshot);
  final stageLabel = stageLabelForSnapshot(snapshot, language: language);
  final detailText = snapshot.lastError != null
      ? (language == AppLanguage.simplifiedChinese
            ? '需要注意'
            : 'Attention needed')
      : readingTime == '--'
      ? (snapshot.historySync.inProgress
            ? (language == AppLanguage.simplifiedChinese
                  ? '正在等待首次读数'
                  : 'Waiting for first reading')
            : stageLabel)
      : (language == AppLanguage.simplifiedChinese
            ? '更新于 $readingTime'
            : 'Updated $readingTime');

  return LiveActivityPayload(
    sensorName: liveSurfaceBrandName,
    stageCode: stageCode,
    stageLabel: stageLabel,
    valueText: valueText,
    unitText: preferences.unit.label,
    lastReadingText: readingTime,
    lifeText: sensorLifeText(
      snapshot,
      now: effectiveNow,
      language: language,
    ),
    detailText: detailText,
    trendSymbol: trend.symbol,
    deltaText: trend.deltaText,
    isStale: !eligible,
    languageCode: language.nativePayloadCode,
    recordedAtIso8601: displayRecordedAt?.toUtc().toIso8601String(),
  );
}
