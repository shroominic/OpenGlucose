import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/services.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';

import 'app_language_controller.dart';
import 'app_localizations_extension.dart';
import 'display_preferences.dart';
import 'live_activity_payload.dart';

typedef MacosMenuBarReading = ({String text, int expiresAtMs});

MacosMenuBarReading? currentMacosMenuBarReading({
  required CgmSessionSnapshot snapshot,
  required DisplayPreferences preferences,
  required DateTime now,
  AppLanguage language = AppLanguage.english,
  int? restoredThroughMinute,
  DateTime? restoredThroughTime,
}) {
  final reading = snapshot.latestReading;
  if (reading == null) return null;
  final expiresAt = currentReadingDeadline(
    snapshot: snapshot,
    reading: reading,
    preferences: preferences,
    now: now,
    restoredThroughMinute: restoredThroughMinute,
    restoredThroughTime: restoredThroughTime,
  );
  if (expiresAt == null) return null;
  final value = reading.displayValue(preferences);
  final number = language.localizeDecimal(
    preferences.formatDisplayValue(value),
  );
  var text = '$number ${preferences.unit.label}';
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
