import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/services.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';

import 'app_language_controller.dart';
import 'display_preferences.dart';
import 'live_activity_payload.dart';
import 'session_presentation.dart';

typedef MacosMenuBarReading = ({String text, int expiresAtMs});

MacosMenuBarReading? currentMacosMenuBarReading({
  required CgmSessionSnapshot snapshot,
  required DisplayPreferences preferences,
  required DateTime now,
  AppLanguage language = AppLanguage.english,
  int? restoredThroughMinute,
}) {
  final reading = snapshot.latestReading;
  final recordedAt = reading?.recordedAt;
  if (reading == null ||
      recordedAt == null ||
      recordedAt.isAfter(now) ||
      snapshot.stage != CgmSyncStage.ready ||
      snapshot.lastError != null ||
      snapshot.health.error ||
      snapshot.health.malfunction ||
      snapshot.health.signalLost ||
      reading.source == CgmRecordSource.raw ||
      reading.source == CgmRecordSource.calibration ||
      reading.isDisplayProvisional) {
    return null;
  }
  // Reconnect can seed the driver with recent records from disk. Only a new
  // sensor minute can establish a current value on that connection.
  final minute = reading.sensorMinute;
  if (restoredThroughMinute != null &&
      (minute == null || minute <= restoredThroughMinute)) {
    return null;
  }
  if (computeWarmupStatus(snapshot, latestReading: reading, now: now) != null ||
      readingsAfterWarmup(
        [reading],
        sessionStart: snapshot.sessionInfo.sessionStart,
        warmupMinutes: snapshot.sessionInfo.warmupMinutes,
      ).isEmpty) {
    return null;
  }
  final lifecycle = computeSensorLifecycle(
    snapshot,
    latestReading: reading,
    now: now,
  );
  if (lifecycle.isExpired) return null;
  var expiresAt = recordedAt.add(liveReadingFreshness);
  final sensorEndsAt = lifecycle.sessionStart?.add(lifecycle.totalLife);
  if (sensorEndsAt != null && sensorEndsAt.isBefore(expiresAt)) {
    expiresAt = sensorEndsAt;
  }
  final value = reading.displayValue(preferences);
  if (!expiresAt.isAfter(now) || !value.isFinite || value <= 0) return null;
  var text =
      '${preferences.formatDisplayValue(value)} ${preferences.unit.label}';
  if (preferences.calibrationScale != 1 || preferences.calibrationOffset != 0) {
    final l10n = lookupAppLocalizations(language.locale);
    text = '$text · ${l10n.macosMenuBarAdjusted}';
  }
  return (
    text: text,
    expiresAtMs: expiresAt.millisecondsSinceEpoch,
  );
}

/// Publishes only a formatted value, unit and deadline to the local Mac menu.
class MacosMenuBar {
  static const _channel = MethodChannel('com.openglucose.app/macos_status');
  MacosMenuBarReading? _lastReading;
  bool _sent = false;

  Future<void> setReading(MacosMenuBarReading? reading) async {
    if (_sent && _lastReading == reading) return;
    _sent = true;
    _lastReading = reading;
    try {
      await _channel.invokeMethod<void>(
        'setReading',
        reading == null
            ? null
            : {'text': reading.text, 'expiresAtMs': reading.expiresAtMs},
      );
    } on MissingPluginException {
      // The receiver is absent alongside Dart-only tests or during teardown.
      _sent = false;
    } on PlatformException {
      if (_lastReading == reading) {
        _sent = false;
        if (reading != null) await setReading(null);
      }
    }
  }
}
