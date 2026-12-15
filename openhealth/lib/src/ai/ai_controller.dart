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
  }) : _store = store,
       _repository = repository,
       _transport = transport ?? HttpAiTransport();

  final AiSettingsStore _store;
  final HealthRepository _repository;
  final HttpAiTransport _transport;

  AiSettings get settings => _store.loadSettings();

  Future<bool> hasApiKey() => _store.hasApiKey();

  /// Builds the active provider from current settings + secure key.
  ///
  /// Returns a [NullAiProvider] when AI is disabled or no key is present.
  Future<AiProvider> buildProvider() async {
    final revision = _store.revision;
    bool isAuthorized() => revision == _store.revision;
    final settings = _store.loadSettings();
    if (!settings.enabled) return const NullAiProvider();
    final key = await _store.readApiKey(forProvider: settings);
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
        return _transport.call(request, config, isAuthorized: isAuthorized);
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
      isAuthorized: () => revision == _store.revision,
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
