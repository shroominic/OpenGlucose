import 'dart:convert';

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ai_settings.dart';
import 'http_transport.dart';

/// The destination and secret are one secure item. Public preferences alone
/// never prove that a retained key belongs to the displayed provider.
class _BoundCredential {
  const _BoundCredential(this.key, this.endpoint, this.authScheme);

  final String key;
  final String endpoint;
  final String authScheme;

  bool matches(AiSettings? settings) {
    if (settings == null || settings.authScheme.name != authScheme) {
      return false;
    }
    try {
      return HttpAiTransport.resolveEndpoint(settings.baseUrl).toString() ==
          endpoint;
    } on AiGenerationException {
      return false;
    }
  }

  String encode() => jsonEncode({
    'version': 1,
    'key': key,
    'endpoint': endpoint,
    'authScheme': authScheme,
  });

  static _BoundCredential? decode(String? raw) {
    if (raw == null) return null;
    try {
      if (jsonDecode(raw) case {
        'version': 1,
        'key': final String key,
        'endpoint': final String endpoint,
        'authScheme': final String scheme,
      } when key.trim().isNotEmpty) {
        return _BoundCredential(key, endpoint, scheme);
      }
    } on FormatException {
      // A damaged record remains removable, but must never be used.
    }
    return null;
  }
}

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
  static const _legacyKey = 'openHealth.ai.apiKey';
  static const _credentialKey = 'openHealth.ai.credential.v1';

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
  Future<void> _mobileWrites = Future<void>.value();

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
    final raw = _preferences.get(_settingsKey);
    final stored = AiSettings.decode(raw is String ? raw : null);
    if (!sessionOnly) return stored;
    return _session?.settings ?? stored.copyWith(enabled: false);
  }

  // Do not authorize a credential against fallback settings after reinstall,
  // a preferences reset or a partial/corrupted record.
  AiSettings? _explicitMobileSettings() {
    final raw = _preferences.get(_settingsKey);
    if (raw is! String) return null;
    try {
      final data = jsonDecode(raw);
      if (data is! Map<String, Object?>) return null;
      final model = data['model'];
      if (data['enabled'] is bool &&
          data['baseUrl'] is String &&
          model is String &&
          model.trim().isNotEmpty &&
          AiAuthScheme.values.any(
            (scheme) => scheme.name == data['authScheme'],
          )) {
        return AiSettings.fromJson(data);
      }
    } on FormatException {
      // Missing settings require re-entry, even for the default endpoint.
    }
    return null;
  }

  /// An existing credential must never follow an edit to the destination.
  bool canReuseKey(AiSettings next) {
    if (!sessionOnly) {
      final current = _explicitMobileSettings();
      return current != null &&
          current.authScheme == next.authScheme &&
          HttpAiTransport.resolveEndpoint(current.baseUrl) ==
              HttpAiTransport.resolveEndpoint(next.baseUrl);
    }
    final current = _session?.settings;
    return current != null &&
        current.baseUrl == next.baseUrl &&
        current.authScheme == next.authScheme;
  }

  /// Check the public fields before showing the host or writing preferences.
  Uri validateProvider(AiSettings settings, String key) {
    if (settings.model.trim().isEmpty) {
      throw const FormatException('Missing model');
    }
    final endpoint = HttpAiTransport.resolveEndpoint(settings.baseUrl);
    // URI normalization can reveal a percent-encoded secret in the
    // confirmation dialog even when the literal input did not contain it.
    final destination = endpoint.toString();
    for (final secret in [key.trim(), if (_session != null) _session!.key]) {
      if (secret.isNotEmpty &&
          (settings.baseUrl.contains(secret) ||
              destination.contains(secret) ||
              settings.model.contains(secret))) {
        throw const FormatException('Credentials belong in the API key field');
      }
    }
    return endpoint;
  }

  /// Check both a replacement and the currently stored credential before
  /// reflecting any public fields in a confirmation or saving them to disk.
  Future<Uri> validateDraft(AiSettings settings, String key) async {
    final endpoint = validateProvider(settings, key);
    final secure = _secure;
    if (secure != null) {
      final saved = _BoundCredential.decode(
        await secure.read(key: _credentialKey),
      );
      final legacy = await secure.read(key: _legacyKey);
      if (saved != null) validateProvider(settings, saved.key);
      if (legacy != null) validateProvider(settings, legacy);
    }
    return endpoint;
  }

  /// A blank key field keeps the current provider's credential. The Mac
  /// preference is always off on disk, including after a successful opt-in.
  Future<int> saveSettings(AiSettings settings, {String? apiKey}) async {
    if (_disposed) throw StateError('AI settings closed');
    final key = apiKey?.trim() ?? '';
    final endpoint = validateProvider(settings, key);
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
    await _queueMobileWrite(() async {
      final previous = await secure.read(key: _credentialKey);
      final legacy = await secure.read(key: _legacyKey);
      if (_revision != revision) throw StateError('AI settings changed');
      final saved = _BoundCredential.decode(previous);
      if (saved != null) validateProvider(settings, saved.key);
      if (legacy != null) validateProvider(settings, legacy);
      if (key.isEmpty &&
          (previous != null || legacy != null) &&
          (saved == null ||
              !saved.matches(_explicitMobileSettings()) ||
              !saved.matches(settings))) {
        throw StateError('Re-enter the key for this provider');
      }
      final oldPreferences = _preferences.get(_settingsKey);
      try {
        await _savePreferences(settings);
        if (_revision != revision) throw StateError('AI settings changed');
        if (key.isNotEmpty) {
          final record = _BoundCredential(
            key,
            endpoint.toString(),
            settings.authScheme.name,
          );
          await secure.write(key: _credentialKey, value: record.encode());
          if (legacy != null) await secure.delete(key: _legacyKey);
        }
      } catch (_) {
        // Keep the prior binding usable if a write failed or the platform
        // reported an error after replacing the item.
        try {
          if (legacy != null && await secure.read(key: _legacyKey) == null) {
            await secure.write(key: _legacyKey, value: legacy);
          }
          if (key.isNotEmpty &&
              await secure.read(key: _credentialKey) != previous) {
            if (previous == null) {
              await secure.delete(key: _credentialKey);
            } else {
              await secure.write(key: _credentialKey, value: previous);
            }
          }
        } finally {
          if (oldPreferences is String) {
            await _preferences.setString(_settingsKey, oldPreferences);
          } else {
            await _preferences.remove(_settingsKey);
          }
        }
        rethrow;
      }
    });
    return revision;
  }

  // Serialize mobile writes and removals. The revision revokes in-flight
  // requests immediately, while a late secure write cannot undo a removal.
  Future<void> _queueMobileWrite(Future<void> Function() write) {
    final pending = _mobileWrites.then((_) => write());
    _mobileWrites = pending.catchError((Object _) {});
    return pending;
  }

  Future<void> _savePreferences(AiSettings settings) async {
    if (!await _preferences.setString(_settingsKey, settings.encode())) {
      throw StateError('Could not save AI settings');
    }
  }

  Future<String?> readApiKey({AiSettings? forProvider}) async {
    if (_disposed) return null;
    if (sessionOnly) return _session?.key;
    final revision = _revision;
    await _mobileWrites;
    final saved = _BoundCredential.decode(
      await _secure!.read(key: _credentialKey),
    );
    if (_disposed ||
        _revision != revision ||
        saved == null ||
        !saved.matches(_explicitMobileSettings()) ||
        (forProvider != null && !saved.matches(forProvider))) {
      return null;
    }
    return saved.key;
  }

  /// Include legacy and damaged items so the user can explicitly remove one.
  Future<bool> hasStoredCredential() async {
    if (_disposed) return false;
    if (sessionOnly) return _session != null;
    await _mobileWrites;
    return await _secure!.read(key: _credentialKey) != null ||
        await _secure.read(key: _legacyKey) != null;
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
    final secure = _secure;
    if (secure != null) {
      await _queueMobileWrite(() async {
        await secure.delete(key: _credentialKey);
        await secure.delete(key: _legacyKey);
      });
    }
  }
}
