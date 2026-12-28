import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_localizations_extension.dart';
import 'experiment_reminder.dart';

/// Only the visibility choice belongs in shared preferences. No trial or
/// journal information is stored here, and a missing or invalid key is off.
class ExperimentPreferences extends ValueNotifier<bool> {
  ExperimentPreferences(
    this._store, {
    ExperimentReminder reminder = const ExperimentReminder(),
  }) : _reminder = reminder,
       super(_store.get(storageKey) == true);

  static const storageKey = 'openHealth.experiments.enabled.v1';
  final SharedPreferences _store;
  final ExperimentReminder _reminder;
  Future<void> _pending = Future<void>.value();
  bool _disposed = false;

  /// Publish committed changes in tap order. A rejected write must never
  /// briefly enable guidance. Do not report that guidance is off while a
  /// system reminder may still be pending.
  Future<bool> save({required bool enabled}) {
    final result = _pending.then((_) async {
      if (_disposed) return false;
      if (enabled == value) return true;
      if (!enabled && _reminder.supported) {
        try {
          await _reminder.cancel();
        } catch (_) {
          return false;
        }
      }
      try {
        if (await _store.setBool(storageKey, enabled)) {
          if (!_disposed) value = enabled;
          return true;
        }
      } catch (_) {
        // A platform failure can reject a write by throwing or returning false.
      }
      try {
        // SharedPreferences updates its cache before the platform replies.
        await _store.reload();
      } catch (_) {
        // Keep the last committed choice in memory.
      }
      return false;
    });
    _pending = result.then((_) {});
    return result;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class ExperimentScope extends InheritedNotifier<ExperimentPreferences> {
  const ExperimentScope({
    required ExperimentPreferences controller,
    required super.child,
    super.key,
  }) : super(notifier: controller);

  static ExperimentPreferences? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ExperimentScope>()?.notifier;
}

/// The same optional choice on first run and in Settings. A change here never
/// requests notification access. Reminders are chosen per trial.
class ExperimentSwitch extends StatelessWidget {
  const ExperimentSwitch({this.inSettings = false, super.key});

  final bool inSettings;

  @override
  Widget build(BuildContext context) {
    final preferences = ExperimentScope.maybeOf(context);
    if (preferences == null) return const SizedBox.shrink();
    final l = context.l10n;
    return SwitchListTile.adaptive(
      key: const ValueKey('guided-experiments-toggle'),
      contentPadding: inSettings
          ? const EdgeInsets.symmetric(horizontal: 6)
          : const EdgeInsets.only(top: 12),
      secondary: inSettings
          ? const Icon(Icons.science_outlined, size: 22)
          : null,
      title: Text(l.experimentsGuided),
      subtitle: Text(
        inSettings && preferences.value
            ? l.experimentsDisableHint
            : l.experimentsPreferenceHint,
      ),
      value: preferences.value,
      onChanged: (enabled) async {
        if (await preferences.save(enabled: enabled) || !context.mounted) {
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.experimentsPreferenceError)),
        );
      },
    );
  }
}
