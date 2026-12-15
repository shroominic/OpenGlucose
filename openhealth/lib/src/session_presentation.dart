import 'package:cgm_aidex/cgm_aidex.dart';
import 'package:cgm_ble/cgm_ble.dart';
import 'package:cgm_core/cgm_core.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';

import 'app_language_controller.dart';
import 'display_preferences.dart';
import 'sensor_driver_policy.dart';

DateTime? clampedDisplayRecordedAt(DateTime? recordedAt, {DateTime? now}) {
  if (recordedAt == null) {
    return null;
  }
  final effectiveNow = now ?? DateTime.now();
  final localRecordedAt = recordedAt.toLocal();
  if (localRecordedAt.isAfter(effectiveNow) &&
      localRecordedAt.difference(effectiveNow) <= const Duration(minutes: 2)) {
    return effectiveNow;
  }
  return localRecordedAt;
}

String readingTimeText(
  CgmReading? reading, {
  DateTime? now,
  AppLanguage language = AppLanguage.english,
}) {
  final recordedAt = clampedDisplayRecordedAt(reading?.recordedAt, now: now);
  if (recordedAt == null) {
    return '--';
  }
  // A glucose timestamp is numeric in all supported languages. Formatting it
  // directly avoids a dependency on global intl locale initialization in
  // background payload builders and keeps Android/iOS live surfaces aligned.
  final hour = recordedAt.hour.toString().padLeft(2, '0');
  final minute = recordedAt.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}

enum WarmupPhase { warming, waiting }

class WarmupStatus {
  const WarmupStatus({
    required this.phase,
    required this.elapsedMinutes,
    required this.remainingMinutes,
    required this.totalMinutes,
  });

  final WarmupPhase phase;
  final int elapsedMinutes;
  final int remainingMinutes;
  final int totalMinutes;
}

WarmupStatus? computeWarmupStatus(
  CgmSessionSnapshot snapshot, {
  CgmReading? latestReading,
  DateTime? now,
}) {
  final sessionStart = snapshot.sessionInfo.sessionStart;
  final reportedElapsed = snapshot.sessionInfo.elapsedMinutes;
  if (sessionStart == null && reportedElapsed == null) {
    return null;
  }
  final total = snapshot.sessionInfo.warmupMinutes;
  if (total <= 0) {
    return null;
  }
  final effectiveNow = now ?? DateTime.now();
  // Prefer the sensor's monotonic session counter over wall-clock arithmetic.
  // Phone clock changes and delayed session-start discovery must not shorten or
  // extend the warmup shown to the user.
  final elapsed =
      reportedElapsed ?? effectiveNow.difference(sessionStart!).inMinutes;
  if (elapsed < 0) {
    return WarmupStatus(
      phase: WarmupPhase.warming,
      elapsedMinutes: 0,
      remainingMinutes: total,
      totalMinutes: total,
    );
  }
  if (elapsed < total) {
    // Inside the warmup window readings are unreliable (sensor noise during
    // equilibration), so the warmup countdown always wins over any value the
    // sensor happens to broadcast.
    return WarmupStatus(
      phase: WarmupPhase.warming,
      elapsedMinutes: elapsed,
      remainingMinutes: total - elapsed,
      totalMinutes: total,
    );
  }
  if (latestReading != null) {
    return null;
  }
  return WarmupStatus(
    phase: WarmupPhase.waiting,
    elapsedMinutes: elapsed,
    remainingMinutes: 0,
    totalMinutes: total,
  );
}

/// Returns the readings suitable for charts and wellness analytics after the
/// sensor's initial warmup window.
///
/// Sensor-relative minutes are authoritative when present because they remain
/// stable across wall-clock corrections. Timestamp comparison is a fallback
/// for normalized readings that do not carry a sensor minute. If neither can
/// place a reading relative to activation, the reading is retained rather than
/// silently discarding data of unknown provenance.
List<CgmReading> readingsAfterWarmup(
  Iterable<CgmReading> readings, {
  required int warmupMinutes,
  DateTime? sessionStart,
}) {
  if (warmupMinutes <= 0) {
    return List<CgmReading>.unmodifiable(readings);
  }
  final warmupEndsAt = sessionStart?.add(Duration(minutes: warmupMinutes));
  return List<CgmReading>.unmodifiable(
    readings.where((reading) {
      final sensorMinute = reading.sensorMinute;
      if (sensorMinute != null) {
        return sensorMinute >= warmupMinutes;
      }
      final recordedAt = reading.recordedAt;
      if (recordedAt != null && warmupEndsAt != null) {
        return !recordedAt.isBefore(warmupEndsAt);
      }
      return true;
    }),
  );
}

String warmupBigValueText(WarmupStatus status) {
  return switch (status.phase) {
    WarmupPhase.warming => status.remainingMinutes.toString(),
    WarmupPhase.waiting => '…',
  };
}

String warmupUnitText(
  WarmupStatus status, {
  AppLanguage language = AppLanguage.english,
}) {
  final l10n = lookupAppLocalizations(language.locale);
  return switch (status.phase) {
    WarmupPhase.warming => l10n.minutesShort,
    WarmupPhase.waiting => l10n.warmupWaitingUnit,
  };
}

String warmupSubtext(
  WarmupStatus status, {
  AppLanguage language = AppLanguage.english,
}) {
  final l10n = lookupAppLocalizations(language.locale);
  return switch (status.phase) {
    WarmupPhase.warming => l10n.warmingUp,
    WarmupPhase.waiting => l10n.warmupComplete,
  };
}

String warmupStageLabel(
  WarmupStatus status, {
  AppLanguage language = AppLanguage.english,
}) {
  final l10n = lookupAppLocalizations(language.locale);
  return switch (status.phase) {
    WarmupPhase.warming => l10n.warmup,
    WarmupPhase.waiting => l10n.waiting,
  };
}

/// Wear life used by the AiDEX X demo scenarios.
const Duration kSensorLifeDuration = aidexSensorLifetime;

/// When less than this remains, the sensor is treated as "expiring soon" and
/// the lifecycle card shows a heads-up to have a replacement ready.
const Duration kSensorExpiringSoonThreshold = Duration(hours: 12);

String sensorLifeText(
  CgmSessionSnapshot snapshot, {
  DateTime? now,
  AppLanguage language = AppLanguage.english,
}) {
  final l10n = lookupAppLocalizations(language.locale);
  final lifecycle = computeSensorLifecycle(snapshot, now: now);
  if (lifecycle.isExpired) {
    return l10n.sensorExpired;
  }
  final remaining = lifecycle.remaining;
  if (remaining == null) {
    return l10n.lifeRemainingUnavailable;
  }
  if (remaining < const Duration(days: 1)) {
    final hours = remaining.inHours <= 0 ? 1 : remaining.inHours;
    return l10n.hoursLeft(hours);
  }
  // Count a partial first day as a day of life.
  final days = (remaining.inMicroseconds / Duration.microsecondsPerDay).ceil();
  return l10n.daysLeft(days);
}

/// Lifecycle phase of the sensor derived purely from session timing + health.
enum SensorLifecyclePhase {
  /// Session start or expected wear time is unavailable.
  unknown,

  /// Inside the sensor's warmup window.
  warmup,

  /// Normal in-life operation.
  active,

  /// Within [kSensorExpiringSoonThreshold] of end-of-life — replace soon.
  expiringSoon,

  /// Past the expected wear time, or stopped / flagged expired by the sensor.
  expired,
}

/// A self-contained, testable view-model for the sensor lifecycle card.
///
/// Derived from the session timing (`sessionStart` / `warmupMinutes`) plus the
/// expiry/stopped health flags. Pure: pass `now` in tests for determinism.
class SensorLifecycle {
  const SensorLifecycle({
    required this.phase,
    required this.lifeUsedFraction,
    required this.age,
    required this.remaining,
    required this.totalLife,
    this.sessionStart,
    this.warmup,
  });

  final SensorLifecyclePhase phase;

  /// Fraction (0.0–1.0) of the expected wear time consumed, if known.
  final double lifeUsedFraction;

  /// Time since the sensor session started (clamped to >= 0).
  final Duration age;

  /// Null if an end cannot be estimated, zero when expired.
  final Duration? remaining;

  final Duration? totalLife;
  final DateTime? sessionStart;

  DateTime? get endsAt {
    final life = totalLife;
    return life == null ? null : sessionStart?.add(life);
  }

  /// Non-null only while warming up.
  final WarmupStatus? warmup;

  /// Whole-percent of life used, 0–100.
  int get lifeUsedPercent => (lifeUsedFraction * 100).round().clamp(0, 100);

  bool get isExpired => phase == SensorLifecyclePhase.expired;
  bool get isExpiringSoon => phase == SensorLifecyclePhase.expiringSoon;
  bool get isWarmingUp => phase == SensorLifecyclePhase.warmup;
}

/// Computes the [SensorLifecycle] for [snapshot] as of [now].
SensorLifecycle computeSensorLifecycle(
  CgmSessionSnapshot snapshot, {
  CgmReading? latestReading,
  DateTime? now,
}) {
  final effectiveNow = now ?? DateTime.now();
  final sessionStart = snapshot.sessionInfo.sessionStart;
  final totalLife = sensorLifetime(
    snapshot.sessionInfo,
    snapshot.sensor.driverId,
  );

  // A stopped session or an explicit expired health flag means the sensor is
  // done even if its expected wear time or activation date is unknown.
  final stoppedOrFlagged =
      snapshot.sessionInfo.sessionStopped || snapshot.health.expired;

  final rawAge = sessionStart == null
      ? Duration.zero
      : effectiveNow.difference(sessionStart);
  final age = rawAge.isNegative ? Duration.zero : rawAge;
  final remaining = sessionStart == null || totalLife == null
      ? null
      : totalLife - age;
  final fraction = totalLife == null
      ? 0.0
      : (age.inSeconds / totalLife.inSeconds).clamp(0.0, 1.0);

  final warmup = computeWarmupStatus(
    snapshot,
    latestReading: latestReading,
    now: effectiveNow,
  );

  final SensorLifecyclePhase phase;
  if (stoppedOrFlagged || (remaining != null && remaining <= Duration.zero)) {
    phase = SensorLifecyclePhase.expired;
  } else if (warmup != null && warmup.phase == WarmupPhase.warming) {
    phase = SensorLifecyclePhase.warmup;
  } else if (remaining == null) {
    phase = SensorLifecyclePhase.unknown;
  } else if (remaining <= kSensorExpiringSoonThreshold) {
    phase = SensorLifecyclePhase.expiringSoon;
  } else {
    phase = SensorLifecyclePhase.active;
  }

  return SensorLifecycle(
    phase: phase,
    lifeUsedFraction: phase == SensorLifecyclePhase.expired ? 1.0 : fraction,
    age: age,
    remaining: phase == SensorLifecyclePhase.expired
        ? Duration.zero
        : remaining,
    totalLife: totalLife,
    sessionStart: sessionStart,
    warmup: phase == SensorLifecyclePhase.warmup ? warmup : null,
  );
}

/// "3d 4h" style compact duration for the lifecycle card.
String compactDurationText(
  Duration duration, {
  AppLanguage language = AppLanguage.english,
}) {
  final l10n = lookupAppLocalizations(language.locale);
  if (duration <= Duration.zero) return l10n.timeframeHoursShort(0);
  final days = duration.inDays;
  final hours = duration.inHours % 24;
  final minutes = duration.inMinutes % 60;
  final parts = days > 0
      ? [
          l10n.timeframeDaysShort(days),
          if (hours > 0) l10n.timeframeHoursShort(hours),
        ]
      : [
          if (hours > 0) l10n.timeframeHoursShort(hours),
          if (minutes > 0 || hours == 0) l10n.timeframeMinutesShort(minutes),
        ];
  return parts.join(language == AppLanguage.simplifiedChinese ? '' : ' ');
}

/// "Last synced 2 min ago" style relative text for the most recent reading.
String lastSyncText(
  DateTime? lastSyncAt, {
  DateTime? now,
  AppLanguage language = AppLanguage.english,
}) {
  final l10n = lookupAppLocalizations(language.locale);
  if (lastSyncAt == null) {
    return l10n.notSyncedYet;
  }
  final effectiveNow = now ?? DateTime.now();
  final delta = effectiveNow.difference(lastSyncAt.toLocal());
  if (delta.isNegative || delta < const Duration(seconds: 45)) {
    return l10n.syncedJustNow;
  }
  if (delta < const Duration(hours: 1)) {
    return l10n.syncedMinutesAgo(delta.inMinutes);
  }
  if (delta < const Duration(days: 1)) {
    return l10n.syncedHoursAgo(delta.inHours);
  }
  return l10n.syncedDaysAgo(delta.inDays);
}

int? historySyncPercent(CgmHistorySyncState historySync) {
  if (!historySync.inProgress || historySync.totalAvailable <= 0) {
    return null;
  }
  final ratio = historySync.storedCount / historySync.totalAvailable;
  return (ratio * 100).clamp(0, 100).round();
}

String stageLabelForSnapshot(
  CgmSessionSnapshot snapshot, {
  AppLanguage language = AppLanguage.english,
}) {
  final l10n = lookupAppLocalizations(language.locale);
  final hasData = snapshot.latestReading != null || snapshot.history.isNotEmpty;

  if (snapshot.stage == CgmSyncStage.error) {
    return l10n.stageError;
  }
  if (snapshot.stage == CgmSyncStage.disconnected) {
    // The controller enters "connecting" when it schedules a retry. A
    // retained chart alone is no indication that a reconnect is in progress.
    return l10n.stageDisconnected;
  }
  if (snapshot.stage == CgmSyncStage.ready) {
    if (snapshot.historySync.inProgress && !hasData) {
      return l10n.stageSettingUp;
    }
    return l10n.stageConnected;
  }
  if (snapshot.stage == CgmSyncStage.connecting ||
      snapshot.stage == CgmSyncStage.bonding ||
      snapshot.stage == CgmSyncStage.pairing ||
      snapshot.stage == CgmSyncStage.activating ||
      snapshot.stage == CgmSyncStage.syncing) {
    return hasData ? l10n.stageReconnecting : l10n.stageConnecting;
  }
  return l10n.stageConnecting;
}

String stageCodeForSnapshot(CgmSessionSnapshot snapshot) {
  if (snapshot.stage == CgmSyncStage.error ||
      snapshot.stage == CgmSyncStage.disconnected) {
    return 'error';
  }
  if (snapshot.stage == CgmSyncStage.ready) {
    return 'live';
  }
  return 'progress';
}

bool shouldShowPrimaryError(CgmSessionSnapshot snapshot) {
  if (snapshot.lastError == null || snapshot.lastError!.isEmpty) {
    return false;
  }
  if (snapshot.stage == CgmSyncStage.error) {
    return true;
  }
  if (snapshot.stage == CgmSyncStage.disconnected) {
    return true;
  }
  return false;
}

/// Returns an actionable, localized fallback for an app-owned operation.
///
/// [operation] is an internal stable identifier. It is deliberately not
/// included in the returned text: platform exceptions can contain native
/// details, identifiers, or implementation names that do not belong in the
/// normal UI.
String safeOperationFailureText(
  String operation, {
  AppLanguage language = AppLanguage.english,
}) {
  final l10n = lookupAppLocalizations(language.locale);
  return switch (operation) {
    'Sensor scan' => l10n.scanFailed,
    'Connection' => l10n.sensorConnectionFailed,
    'Refresh' => l10n.sensorRefreshFailed,
    'Sync' => l10n.sensorSyncFailed,
    'History refresh' => l10n.sensorHistoryRefreshFailed,
    'Diagnostics refresh' || 'Calibration load' => l10n.sensorDetailsFailed,
    'Sensor transfer check' => l10n.sensorMoveCheckFailed,
    'Sensor transfer' => l10n.sensorMoveStopped,
    'Disconnecting sensor session' => l10n.sessionCleanupFailed,
    'Cleaning active history' ||
    'Clearing stored history' => l10n.localHistoryFailed,
    'Clearing the selected sensor' => l10n.clearSelectionFailed,
    'Clearing sensor transfer state' => l10n.clearSensorMoveFailed,
    'Updating lock-screen privacy' ||
    'Reading lock-screen privacy' => l10n.lockPrivacyFailed,
    'Updating private lock-screen state' => l10n.lockDisplayFailed,
    'Saving verified sensor selection' => l10n.saveSelectionFailed,
    'Saving history' => l10n.saveSensorHistoryFailed,
    'Clearing private background state' => l10n.clearLockStateFailed,
    _ => l10n.appActionFailed,
  };
}

/// Returns a localized, identifier-free message for the explicit sensor move
/// flow. This intentionally maps the closed failure kind instead of exposing
/// driver-provided diagnostic text, so the app remains localized even if that
/// text changes.
String userMessageForBondTransferFailure(
  CgmBondTransferException failure, {
  AppLanguage language = AppLanguage.english,
}) {
  final l10n = lookupAppLocalizations(language.locale);
  return switch (failure.kind) {
    CgmBondTransferFailureKind.unsupportedPlatform => l10n.moveAndroidOnly,
    CgmBondTransferFailureKind.sessionNotReady => l10n.moveConnectFirst,
    CgmBondTransferFailureKind.linkNotAuthenticated => l10n.moveUnauthenticated,
    CgmBondTransferFailureKind.localBondMissing => l10n.moveNoLocalBond,
    CgmBondTransferFailureKind.bondStateUnavailable => l10n.moveBondUnconfirmed,
    CgmBondTransferFailureKind.serviceUnavailable ||
    CgmBondTransferFailureKind.featureUnavailable ||
    CgmBondTransferFailureKind.featureMalformed ||
    CgmBondTransferFailureKind.procedureUnsupported => l10n.moveUnsupported,
    CgmBondTransferFailureKind.authorizationCodeRequired =>
      l10n.moveCodeRequired,
    CgmBondTransferFailureKind.featureChanged => l10n.moveFeatureChanged,
    CgmBondTransferFailureKind.statePersistenceFailed => l10n.moveSaveFailed,
    CgmBondTransferFailureKind.sensorResponseUnknown =>
      l10n.interruptedMoveUnknown,
    CgmBondTransferFailureKind.sensorRejected => l10n.moveRejected,
    CgmBondTransferFailureKind.disconnectUnconfirmed =>
      l10n.moveDisconnectUnconfirmed,
    CgmBondTransferFailureKind.localBondRemovalFailed ||
    CgmBondTransferFailureKind.localBondRemovalUnconfirmed =>
      l10n.moveOldBondRemains,
  };
}

/// Returns the safety-critical, localized message for a persisted interrupted
/// sensor move. [state] is intentionally a closed value written by the app or
/// driver; unknown values receive a cautious generic message.
String interruptedBondTransferText(
  String? state, {
  AppLanguage language = AppLanguage.english,
}) {
  final l10n = lookupAppLocalizations(language.locale);
  return switch (state) {
    'unknown' || 'outcome-unknown' => l10n.interruptedMoveUnknown,
    'sensor-accepted' => l10n.interruptedMoveAccepted,
    _ => l10n.interruptedMoveReview,
  };
}

String? _bondTransferMessageForSnapshot(
  CgmSessionSnapshot snapshot, {
  required AppLanguage language,
}) {
  final diagnostic = snapshot.metadata[cgmBondTransferDiagnosticMetadataKey];
  final failure = switch (diagnostic) {
    'cgm.bond-transfer.android-required' => const CgmBondTransferException(
      CgmBondTransferFailureKind.unsupportedPlatform,
      outcome: CgmBondTransferOutcome.notStarted,
    ),
    'cgm.bond-transfer.session-not-ready' => const CgmBondTransferException(
      CgmBondTransferFailureKind.sessionNotReady,
      outcome: CgmBondTransferOutcome.notStarted,
    ),
    'cgm.bond-transfer.link-not-authenticated' =>
      const CgmBondTransferException(
        CgmBondTransferFailureKind.linkNotAuthenticated,
        outcome: CgmBondTransferOutcome.notStarted,
      ),
    'cgm.bond-transfer.local-bond-missing' => const CgmBondTransferException(
      CgmBondTransferFailureKind.localBondMissing,
      outcome: CgmBondTransferOutcome.notStarted,
    ),
    'cgm.bond-transfer.bond-state-unavailable' =>
      const CgmBondTransferException(
        CgmBondTransferFailureKind.bondStateUnavailable,
        outcome: CgmBondTransferOutcome.notStarted,
      ),
    'cgm.bond-transfer.service-unavailable' => const CgmBondTransferException(
      CgmBondTransferFailureKind.serviceUnavailable,
      outcome: CgmBondTransferOutcome.notStarted,
    ),
    'cgm.bond-transfer.feature-unavailable' => const CgmBondTransferException(
      CgmBondTransferFailureKind.featureUnavailable,
      outcome: CgmBondTransferOutcome.notStarted,
    ),
    'cgm.bond-transfer.feature-malformed' => const CgmBondTransferException(
      CgmBondTransferFailureKind.featureMalformed,
      outcome: CgmBondTransferOutcome.notStarted,
    ),
    'cgm.bond-transfer.authorization-code-required' =>
      const CgmBondTransferException(
        CgmBondTransferFailureKind.authorizationCodeRequired,
        outcome: CgmBondTransferOutcome.notStarted,
      ),
    'cgm.bond-transfer.procedure-unsupported' => const CgmBondTransferException(
      CgmBondTransferFailureKind.procedureUnsupported,
      outcome: CgmBondTransferOutcome.notStarted,
    ),
    'cgm.bond-transfer.feature-changed' => const CgmBondTransferException(
      CgmBondTransferFailureKind.featureChanged,
      outcome: CgmBondTransferOutcome.notStarted,
    ),
    'cgm.bond-transfer.state-persistence-failed' =>
      const CgmBondTransferException(
        CgmBondTransferFailureKind.statePersistenceFailed,
        outcome: CgmBondTransferOutcome.notStarted,
      ),
    'cgm.bond-transfer.sensor-response-unknown' =>
      const CgmBondTransferException(
        CgmBondTransferFailureKind.sensorResponseUnknown,
        outcome: CgmBondTransferOutcome.unknown,
      ),
    'cgm.bond-transfer.sensor-rejected' => const CgmBondTransferException(
      CgmBondTransferFailureKind.sensorRejected,
      outcome: CgmBondTransferOutcome.notStarted,
    ),
    'cgm.bond-transfer.disconnect-unconfirmed' =>
      const CgmBondTransferException(
        CgmBondTransferFailureKind.disconnectUnconfirmed,
        outcome: CgmBondTransferOutcome.sensorAccepted,
      ),
    'cgm.bond-transfer.local-bond-removal-failed' =>
      const CgmBondTransferException(
        CgmBondTransferFailureKind.localBondRemovalFailed,
        outcome: CgmBondTransferOutcome.sensorAccepted,
      ),
    'cgm.bond-transfer.local-bond-removal-unconfirmed' =>
      const CgmBondTransferException(
        CgmBondTransferFailureKind.localBondRemovalUnconfirmed,
        outcome: CgmBondTransferOutcome.sensorAccepted,
      ),
    _ => null,
  };
  if (failure != null) {
    return userMessageForBondTransferFailure(failure, language: language);
  }
  if (snapshot.metadata.containsKey(cgmBondTransferStateMetadataKey)) {
    return interruptedBondTransferText(
      snapshot.metadata[cgmBondTransferStateMetadataKey],
      language: language,
    );
  }
  return null;
}

String? primaryErrorTextForSnapshot(
  CgmSessionSnapshot snapshot, {
  AppLanguage language = AppLanguage.english,
}) {
  if (!shouldShowPrimaryError(snapshot)) {
    return null;
  }
  final bleFailure = BleFailure.fromMetadata(snapshot.metadata);
  if (bleFailure != null) {
    return userMessageForBleFailure(bleFailure, language: language);
  }
  return _bondTransferMessageForSnapshot(snapshot, language: language) ??
      safeOperationFailureText('Connection', language: language);
}

/// Compile-time gate for privacy-safe support codes in explicitly marked
/// private test builds. Normal release builds compile this to false.
const bool kOgPrivateSupport = bool.fromEnvironment(
  'OG_PRIVATE_SUPPORT',
  defaultValue: false,
);

/// Returns a copyable, identifier-free setup code for a known AiDEX phase.
///
/// No general snapshot metadata is copied. BLE fields come exclusively from
/// [BleFailure.fromMetadata], which rejects unknown enum values and sanitizes
/// diagnostic codes before returning them.
String? privateBleSupportCodeForSnapshot(CgmSessionSnapshot snapshot) {
  final phase = snapshot.metadata[aidexSetupPhaseMetadataKey];
  if (phase == null || !AidexSetupPhase.values.contains(phase)) {
    return null;
  }
  final fields = <String>['OGSUP1', 'phase=$phase'];
  if (phase == AidexSetupPhase.subscribe) {
    final step = snapshot.metadata[aidexSubscribeStepMetadataKey];
    final attempt = snapshot.metadata[aidexSubscribeAttemptMetadataKey];
    if (step != null &&
        AidexSubscribeStep.values.contains(step) &&
        attempt != null &&
        AidexSubscribeAttempt.values.contains(attempt)) {
      fields
        ..add('step=$step')
        ..add('attempt=$attempt');
    }
  }
  final failure = BleFailure.fromMetadata(snapshot.metadata);
  if (failure != null) {
    fields
      ..add('op=${failure.operation.name}')
      ..add('kind=${failure.kind.name}')
      ..add('code=${failure.diagnosticCode}');
  }
  return fields.join(' ');
}

bool shouldOfferPrivateBleSupportCode(CgmSessionSnapshot snapshot) {
  if (privateBleSupportCodeForSnapshot(snapshot) == null) {
    return false;
  }
  return switch (snapshot.stage) {
    CgmSyncStage.connecting ||
    CgmSyncStage.bonding ||
    CgmSyncStage.pairing ||
    CgmSyncStage.activating ||
    CgmSyncStage.syncing ||
    CgmSyncStage.error ||
    CgmSyncStage.disconnected => true,
    CgmSyncStage.scanning || CgmSyncStage.ready => false,
  };
}

String? userMessageForBleError(
  Object error, {
  AppLanguage language = AppLanguage.english,
}) {
  return error is BleFailure
      ? userMessageForBleFailure(error, language: language)
      : null;
}

String userMessageForBleFailure(
  BleFailure failure, {
  AppLanguage language = AppLanguage.english,
}) {
  final l10n = lookupAppLocalizations(language.locale);
  if (failure.diagnosticCode == aidexUnsupportedRevisionCode) {
    return l10n.sensorRevisionUnsupported;
  }
  return switch (failure.kind) {
    BleFailureKind.permissionRequired => l10n.bluetoothPermissionRequired,
    BleFailureKind.bluetoothOff => l10n.bluetoothOff,
    BleFailureKind.bluetoothUnavailable => l10n.bluetoothUnavailable,
    BleFailureKind.bondRejected => l10n.pairingRejected,
    BleFailureKind.bondTimedOut => l10n.pairingTimedOut,
    BleFailureKind.sensorPossiblyInUse => l10n.sensorPossiblyInUse,
    BleFailureKind.deviceDisconnected => l10n.sensorDisconnected,
    BleFailureKind.operationTimedOut => l10n.bluetoothSetupTimedOut,
    BleFailureKind.unexpected => l10n.bluetoothSetupFailed,
  };
}

bool bleFailureRequiresUserAction(CgmSessionSnapshot snapshot) {
  final failure = BleFailure.fromMetadata(snapshot.metadata);
  return failure != null && !failure.allowsAutomaticRetry;
}

bool snapshotHasBleFailure(CgmSessionSnapshot snapshot) {
  return BleFailure.fromMetadata(snapshot.metadata) != null;
}

bool snapshotAllowsAutomaticReconnect(CgmSessionSnapshot snapshot) {
  if (snapshot.metadata.containsKey(cgmBondTransferStateMetadataKey)) {
    return false;
  }
  return BleFailure.fromMetadata(snapshot.metadata)?.allowsAutomaticRetry ??
      true;
}

class GlucoseTrendSummary {
  const GlucoseTrendSummary({this.symbol = '', this.deltaText = ''});

  final String symbol;
  final String deltaText;

  bool get hasTrend => symbol.isNotEmpty || deltaText.isNotEmpty;
}

GlucoseTrendSummary glucoseTrendSummary(
  List<CgmReading> history,
  DisplayPreferences preferences,
) {
  if (history.length < 2) {
    return const GlucoseTrendSummary();
  }

  final latest = history.last;
  CgmReading? previous;
  for (var index = history.length - 2; index >= 0; index -= 1) {
    final candidate = history[index];
    if (candidate.sensorMinute != latest.sensorMinute ||
        candidate.recordedAt != latest.recordedAt) {
      previous = candidate;
      break;
    }
  }
  if (previous == null) {
    return const GlucoseTrendSummary();
  }

  final deltaMgdl = latest.valueMgdl - previous.valueMgdl;
  final symbol = switch (deltaMgdl) {
    >= 20 => '↑↑',
    >= 8 => '↑',
    > 2 => '↗',
    >= -2 => '→',
    > -8 => '↘',
    > -20 => '↓',
    _ => '↓↓',
  };

  final deltaDisplay = preferences.unit.convertFromMgdl(deltaMgdl);
  final sign = deltaDisplay > 0
      ? '+'
      : deltaDisplay < 0
      ? '-'
      : '';
  final magnitude = deltaDisplay.abs();
  final precision = preferences.unit == GlucoseUnit.mgdl ? 0 : 1;
  final deltaText = sign.isEmpty && magnitude == 0
      ? ''
      : '$sign${magnitude.toStringAsFixed(precision)}';

  return GlucoseTrendSummary(symbol: symbol, deltaText: deltaText);
}
