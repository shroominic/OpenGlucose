import 'package:cgm_core/cgm_core.dart';

import 'ai_settings.dart';
import 'ai_settings_store.dart';
import 'http_transport.dart';

/// Wires [AiSettings] and the user-supplied API key into a concrete
/// [AiProvider] and a ready-to-use [InsightService].
///
/// The store owns the credential lifetime. Disabled or unconfigured
/// providers perform no network I/O.
class AiController {
  AiController({
    required AiSettingsStore store,
    required HealthRepository repository,
    HttpAiTransport? transport,
    bool Function()? isActive,
  }) : _store = store,
       _repository = repository,
       _isActive = isActive,
       _transport = transport ?? HttpAiTransport();

  final AiSettingsStore _store;
  final HealthRepository _repository;
  final HttpAiTransport _transport;
  final bool Function()? _isActive;

  AiSettings get settings => _store.loadSettings();

  Future<bool> hasApiKey() => _store.hasApiKey();

  /// Builds the active provider from current settings + secure key.
  ///
  /// Returns a [NullAiProvider] when AI is disabled or no key is present.
  Future<AiProvider> buildProvider() =>
      _activeProvider(_store, _transport, _isActive);

  /// Explicitly confirmed connectivity check. No database, readings or
  /// free-form prompt can enter this path. Never display the response.
  static Future<bool> testConnection({
    required AiSettingsStore store,
    required bool Function() isActive,
    HttpAiTransport? transport,
  }) async {
    final revision = store.revision;
    bool authorized() => revision == store.revision && isActive();
    final provider = await _activeProvider(
      store,
      transport ?? HttpAiTransport(),
      authorized,
    );
    if (!provider.isEnabled || !authorized()) return false;
    final reply = await provider.generate(
      AiRequest(
        model: provider.modelId!,
        messages: const [AiMessage.user('Reply with exactly OK.')],
        maxTokens: 8,
        temperature: 0,
      ),
    );
    return authorized() && reply == 'OK';
  }

  static Future<AiProvider> _activeProvider(
    AiSettingsStore store,
    HttpAiTransport transport,
    bool Function()? isActive,
  ) async {
    final revision = store.revision;
    bool isAuthorized() =>
        revision == store.revision && (isActive?.call() ?? true);
    final settings = store.loadSettings();
    if (!settings.enabled || !isAuthorized()) return const NullAiProvider();
    final key = await store.readApiKey(forProvider: settings);
    if (key == null || key.trim().isEmpty || !isAuthorized()) {
      return const NullAiProvider();
    }

    return HttpChatAiProvider(
      config: AiProviderConfig(
        baseUrl: settings.baseUrl,
        apiKey: key,
        model: settings.model,
        authScheme: settings.authScheme,
      ),
      transport: (request, config) {
        if (!isAuthorized()) {
          throw const AiGenerationException('AI settings changed.');
        }
        return transport.call(request, config, isAuthorized: isAuthorized);
      },
    );
  }

  /// Builds an [InsightService] bound to the active provider and the local
  /// repository.
  Future<InsightService> buildInsightService() async {
    final revision = _store.revision;
    final provider = await buildProvider();
    return InsightService(
      repository: _repository,
      provider: provider,
      isAuthorized: () =>
          revision == _store.revision && (_isActive?.call() ?? true),
    );
  }

  /// Generates an insight over the last [window] of [readings], returning the
  /// persisted [AiInsight] (or `null` when AI is disabled). Throws
  /// [AiGenerationException] on failure — callers should catch and surface it.
  Future<AiInsight?> generateRecentInsight({
    required List<CgmReading> readings,
    Duration window = const Duration(hours: 24),
    GlucoseUnit unit = GlucoseUnit.mgdl,
    DateTime? now,
  }) async {
    final service = await buildInsightService();
    final end = now ?? DateTime.now();
    return service.generateSummaryInsight(
      readings: readings,
      windowStart: end.subtract(window),
      windowEnd: end,
      unit: unit,
    );
  }
}
