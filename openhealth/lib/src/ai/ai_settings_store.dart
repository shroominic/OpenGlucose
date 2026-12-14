import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ai_settings.dart';
import 'http_transport.dart';

/// Provider preferences never include the key. The app chooses the credential
/// lifetime once, before any call to the platform secure store.
class AiSettingsStore {
  AiSettingsStore({
    required SharedPreferences preferences,
    FlutterSecureStorage? secureStorage,
  }) : _preferences = preferences,
       _secure =
           secureStorage ??
           const FlutterSecureStorage(iOptions: secureIOSOptions);

  AiSettingsStore.session({required SharedPreferences preferences})
    : _preferences = preferences,
      _secure = null;

  static const _settingsKey = 'openHealth.ai.settings';
  static const _apiKeyKey = 'openHealth.ai.apiKey';

  /// Keeps API keys available only while the device is unlocked and prevents
  /// them from migrating to a different device or synchronizing via iCloud.
  static const IOSOptions secureIOSOptions = IOSOptions(
    accessibility: KeychainAccessibility.unlocked_this_device,
    synchronizable: false,
  );

  final SharedPreferences _preferences;
  final FlutterSecureStorage? _secure;
  ({AiSettings settings, String key})? _session;
  bool _disposed = false;
  int _revision = 0;

  bool get sessionOnly => _secure == null;

  /// An approved request belongs to a particular credential and destination.
  /// Replacing or removing either invalidates work that is still waiting.
  int get revision => _revision;

  void dispose() {
    _revision++;
    _disposed = true;
    _session = null;
  }

  /// Loads the non-secret settings (defaults if absent/corrupt).
  AiSettings loadSettings() {
    final stored = AiSettings.decode(_preferences.getString(_settingsKey));
    if (!sessionOnly) return stored;
    return _session?.settings ?? stored.copyWith(enabled: false);
  }

  /// A temporary credential must never follow an edit to the destination.
  bool canReuseKey(AiSettings next) {
    if (!sessionOnly) return true;
    final current = _session?.settings;
    return current != null &&
        current.baseUrl == next.baseUrl &&
        current.authScheme == next.authScheme;
  }

  /// Check the public fields before showing the host or writing preferences.
  Uri validateProvider(AiSettings settings, String key) {
    if (settings.model.isEmpty) throw const FormatException('Missing model');
    for (final secret in [key.trim(), if (_session != null) _session!.key]) {
      if (secret.isNotEmpty &&
          (settings.baseUrl.contains(secret) ||
              settings.model.contains(secret))) {
        throw const FormatException('Credentials belong in the API key field');
      }
    }
    return HttpAiTransport.resolveEndpoint(settings.baseUrl);
  }

  /// A blank key field keeps the current provider's credential. The Mac
  /// preference is always off on disk, including after a successful opt-in.
  Future<int> saveSettings(AiSettings settings, {String? apiKey}) async {
    if (_disposed) throw StateError('AI settings closed');
    final key = apiKey?.trim() ?? '';
    validateProvider(settings, key);
    final secure = _secure;
    if (secure == null) {
      final nextKey = key.isNotEmpty
          ? key
          : canReuseKey(settings)
          ? _session?.key
          : null;
      if (settings.enabled && nextKey == null) {
        throw StateError('A key is required for this provider');
      }
      final revision = ++_revision;
      if (!settings.enabled) _session = null;
      await _savePreferences(settings.copyWith(enabled: false));
      if (_revision != revision) throw StateError('AI settings changed');
      if (settings.enabled && nextKey != null) {
        _session = (settings: settings, key: nextKey);
      }
      return revision;
    }
    final revision = ++_revision;
    await _savePreferences(settings);
    if (key.isNotEmpty) await secure.write(key: _apiKeyKey, value: key);
    return revision;
  }

  Future<void> _savePreferences(AiSettings settings) async {
    if (!await _preferences.setString(_settingsKey, settings.encode())) {
      throw StateError('Could not save AI settings');
    }
  }

  Future<String?> readApiKey() async {
    if (_disposed) return null;
    return sessionOnly ? _session?.key : _secure!.read(key: _apiKeyKey);
  }

  /// Whether a non-empty API key is present, without exposing it.
  Future<bool> hasApiKey() async {
    final key = await readApiKey();
    return key != null && key.trim().isNotEmpty;
  }

  /// Removes the stored API key.
  Future<void> deleteApiKey() async {
    _revision++;
    _session = null;
    await _secure?.delete(key: _apiKeyKey);
  }
}
