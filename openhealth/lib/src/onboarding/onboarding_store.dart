import 'package:shared_preferences/shared_preferences.dart';

import '../display_preferences_store.dart';

/// Persists first-run onboarding state in [SharedPreferences].
///
/// The chosen reference range is shared with the dashboard in mg/dL.
class OnboardingStore {
  const OnboardingStore(this._preferences);

  final SharedPreferences _preferences;

  static const _completedKey = 'openHealth.onboarding.completed';
  DisplayPreferencesStore get _display => DisplayPreferencesStore(_preferences);

  /// Whether the user has already seen (completed or skipped) onboarding.
  bool get isCompleted => _preferences.getBool(_completedKey) ?? false;

  double get targetLowMgdl => _display.load().targetLowMgdl;
  double get targetHighMgdl => _display.load().targetHighMgdl;

  /// Marks onboarding as done. Optionally records the chosen target range
  /// (in mg/dL); when omitted the existing/default range is left intact.
  Future<void> complete({double? targetLowMgdl, double? targetHighMgdl}) async {
    if (targetLowMgdl != null || targetHighMgdl != null) {
      final current = _display.load();
      final low = targetLowMgdl ?? current.targetLowMgdl;
      final high = targetHighMgdl ?? current.targetHighMgdl;
      if (!low.isFinite || !high.isFinite || low <= 0 || high <= low) {
        throw ArgumentError('Target range must be finite and increasing.');
      }
      final saved = await _display.save(
        current.copyWith(targetLowMgdl: low, targetHighMgdl: high),
      );
      if (!saved) throw StateError('Could not save the reference range.');
      await _display.clearLegacyRange();
    }
    if (!await _preferences.setBool(_completedKey, true)) {
      throw StateError('Could not save onboarding completion.');
    }
  }

  /// Test/debug helper: clears persisted onboarding state.
  Future<void> reset() async {
    await _preferences.remove(_completedKey);
    await _display.clearLegacyRange();
  }
}
