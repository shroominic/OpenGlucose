import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../l10n/generated/app_localizations.dart';

/// A single, optional local reminder. No event, sensor or reading identifiers
/// cross this channel. The native scheduler replaces only this app reminder.
class ExperimentReminder {
  const ExperimentReminder();

  static const channelName = 'com.openglucose.app/experiment_reminder';
  static const _channel = MethodChannel(channelName);

  // Reject free text even if a caller accidentally passes an event title.
  static final Set<String> _allowedBodies = {
    for (final locale in AppLocalizations.supportedLocales)
      lookupAppLocalizations(locale).experimentReminderBody,
  };

  bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Request permission only in response to a user's explicit opt-in.
  /// Success means the OS accepted the request. Delivery can be delayed.
  Future<bool> schedule({required DateTime at, required String body}) async {
    if (!supported || !_allowedBodies.contains(body)) return false;
    final delay = at.difference(DateTime.now());
    if (delay <= Duration.zero || delay > const Duration(hours: 2)) {
      return false;
    }
    try {
      return await _channel.invokeMethod<bool>('schedule', {
            'at': at.millisecondsSinceEpoch,
            'body': body,
          }) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Cancellation must not prompt for permission. Surface any failure to the
  /// caller so it can avoid reporting a reminder as successfully removed.
  Future<void> cancel() async {
    if (supported) await _channel.invokeMethod<void>('cancel');
  }
}
