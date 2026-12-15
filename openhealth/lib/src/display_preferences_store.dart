import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'display_preferences.dart';

/// The dashboard and first-run picker must restore the same reference range.
class DisplayPreferencesStore {
  const DisplayPreferencesStore(this._preferences);

  final SharedPreferences _preferences;
  static const _key = 'openHealth.displayPreferences';
  static const _legacyLowKey = 'openHealth.onboarding.targetLowMgdl';
  static const _legacyHighKey = 'openHealth.onboarding.targetHighMgdl';

  DisplayPreferences load() {
    final raw = _preferences.get(_key);
    var fields = <String, Object?>{};
    if (raw is String && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, Object?>) fields = decoded;
      } on FormatException {
        // Leave the original value intact and try the legacy range below.
      }
    }
    // A saved 70–180 range may be a deliberate choice. Only use legacy
    // fields if the newer record has no range, and never write on startup.
    if (fields['targetLowMgdl'] == null && fields['targetHighMgdl'] == null) {
      fields['targetLowMgdl'] = _preferences.get(_legacyLowKey);
      fields['targetHighMgdl'] = _preferences.get(_legacyHighKey);
    }
    return DisplayPreferences.fromJson(fields);
  }

  Future<bool> save(DisplayPreferences value) async {
    try {
      if (await _preferences.setString(_key, jsonEncode(value.toJson()))) {
        return true;
      }
    } catch (_) {
      // A write can return false or throw. Both leave the cache optimistic.
    }
    // SharedPreferences updates its local cache before the platform replies.
    // Do not let a rejected draft become the range on a later Skip or retry.
    await _preferences.reload();
    return false;
  }

  Future<void> clearLegacyRange() async {
    await _preferences.remove(_legacyLowKey);
    await _preferences.remove(_legacyHighKey);
  }
}
