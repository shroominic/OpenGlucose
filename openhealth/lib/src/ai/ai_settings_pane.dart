import 'dart:async';

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';

import '../app_localizations_extension.dart';
import '../display_preferences.dart';
import '../persistence/health_store.dart';
import 'ai_controller.dart';
import 'ai_settings.dart';
import 'ai_settings_store.dart';
import 'http_transport.dart';

enum _AiAction { save, testConnection, generate }

/// Only explicit summary generation can send health data.
class AiSettingsPane extends StatefulWidget {
  const AiSettingsPane({
    super.key,
    required this.store,
    required this.recentReadings,
    this.unit = GlucoseUnit.mgdl,
    this.bounds = const GlucoseRangeBounds(
      lowMgdl: DisplayPreferences.defaultTargetLowMgdl,
      highMgdl: DisplayPreferences.defaultTargetHighMgdl,
    ),
    this.openRepository = openHealthRepository,
    this.transport,
  });

  final AiSettingsStore store;
  final Future<HealthRepository> Function() openRepository;
  final HttpAiTransport? transport;
  final List<CgmReading> recentReadings;
  final GlucoseUnit unit;
  final GlucoseRangeBounds bounds;

  @override
  State<AiSettingsPane> createState() => _AiSettingsPaneState();
}

class _AiSettingsPaneState extends State<AiSettingsPane> {
  AiSettingsStore get _store => widget.store;
  AiSettings _settings = const AiSettings();
  bool _hasKey = false;
  bool _needsReentry = false;
  bool _loading = true;
  bool _loadFailed = false;
  bool _busy = false;
  _AiStatus? _status;

  final _baseUrlController = TextEditingController();
  final _modelController = TextEditingController();
  final _apiKeyController = TextEditingController();
  int _keyFieldRevision = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final settings = _store.loadSettings();
    final bool hasKey;
    final bool needsReentry;
    try {
      hasKey = await _store.hasApiKey();
      needsReentry = !hasKey && await _store.hasStoredCredential();
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
      return;
    }
    if (!mounted) return;
    setState(() {
      _settings = settings;
      _hasKey = hasKey;
      _needsReentry = needsReentry;
      if (needsReentry) {
        _status = const _AiStatus(_AiStatusKind.providerChanged);
      }
      _baseUrlController.text = settings.baseUrl;
      _modelController.text = settings.model;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _baseUrlController.dispose();
    _modelController.dispose();
    _apiKeyController.dispose();
    super.dispose();
  }

  Future<bool> _confirmProvider(
    Uri endpoint,
    AiSettings draft, {
    required _AiAction action,
    required String referenceRange,
  }) async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) {
        final l10n = context.l10n;
        final theme = Theme.of(context);
        return AlertDialog(
          scrollable: true,
          constraints: const BoxConstraints(maxWidth: 540),
          title: Text(switch (action) {
            _AiAction.save => l10n.aiSessionConfirm,
            _AiAction.testConnection => l10n.aiTestTitle,
            _AiAction.generate => l10n.aiSendTitle,
          }),
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(endpoint.origin, style: theme.textTheme.titleMedium),
              Text(endpoint.path),
              Text('${l10n.aiModel} · ${draft.model}'),
              if (_store.sessionOnly) ...[
                const SizedBox(height: 12),
                Text(l10n.aiSessionWarning),
              ],
              const SizedBox(height: 12),
              Text(switch (action) {
                _AiAction.save => l10n.aiSessionLocal,
                _AiAction.testConnection => l10n.aiTestDetails,
                _AiAction.generate => l10n.aiSendDetails,
              }),
              if (action == _AiAction.generate) ...[
                const SizedBox(height: 8),
                Text(
                  '${l10n.referenceRange} · ${context.localizeDecimal(referenceRange)}',
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(switch (action) {
                _AiAction.save => l10n.aiSessionAccept,
                _AiAction.testConnection => l10n.aiTestAccept,
                _AiAction.generate => l10n.aiSendAction,
              }),
            ),
          ],
        );
      },
    );
    return accepted ?? false;
  }

  void _showStatus(_AiStatusKind kind) {
    if (mounted) setState(() => _status = _AiStatus(kind));
  }

  void _providerEdited(String _) {
    if (_status != null) setState(() => _status = null);
  }

  void _discardKeyDraft() {
    // A new EditableText also discards the old field's undo history.
    _apiKeyController.clear();
    _keyFieldRevision++;
  }

  Future<void> _clearKey() async {
    final hadKey = _hasKey || _needsReentry;
    setState(() => _busy = true);
    _discardKeyDraft();
    try {
      await _store.deleteApiKey();
      if (!mounted) return;
      setState(() {
        _hasKey = false;
        _needsReentry = false;
        if (_store.sessionOnly) _settings = _settings.copyWith(enabled: false);
        _status = hadKey ? const _AiStatus(_AiStatusKind.apiKeyRemoved) : null;
      });
    } catch (_) {
      _showStatus(_AiStatusKind.storageFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit(_AiAction action) async {
    if (_busy) return;
    final remote = action != _AiAction.save;
    if (remote && !_settings.enabled) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _status = null;
    });
    final draft = _settings.copyWith(
      baseUrl: _baseUrlController.text.trim(),
      model: _modelController.text.trim(),
    );
    final key = _apiKeyController.text.trim();
    try {
      final Uri endpoint;
      try {
        final beforeValidation = _store.revision;
        endpoint = await _store.validateDraft(draft, key);
        if (!mounted) return;
        if (beforeValidation != _store.revision) {
          _showStatus(_AiStatusKind.providerChanged);
          return;
        }
      } on AiGenerationException {
        _showStatus(_AiStatusKind.invalidProvider);
        return;
      } on FormatException {
        _showStatus(_AiStatusKind.invalidProvider);
        return;
      } catch (_) {
        _showStatus(_AiStatusKind.storageFailed);
        return;
      }
      if (key.isEmpty &&
          (_needsReentry || (_hasKey && !_store.canReuseKey(draft)))) {
        _showStatus(_AiStatusKind.providerChanged);
        return;
      }
      if (draft.enabled &&
          key.isEmpty &&
          !_hasKey &&
          (_store.sessionOnly || remote)) {
        _showStatus(
          _store.sessionOnly
              ? _AiStatusKind.needsKey
              : _AiStatusKind.addApiKeyBeforeTesting,
        );
        return;
      }
      final end = DateTime.now();
      final unit = widget.unit;
      final bounds = widget.bounds;
      final readings = action == _AiAction.generate
          ? GlucoseSummary.eligibleReadings(
              widget.recentReadings,
              windowStart: end.subtract(const Duration(hours: 24)),
              windowEnd: end,
            )
          : const <CgmReading>[];
      if (action == _AiAction.generate &&
          !GlucoseAnalytics.assessCoverage(
            readings,
            AnalyticsTimeframe.last24h,
            now: end,
          ).isSufficient) {
        _showStatus(_AiStatusKind.missingCoverage);
        return;
      }
      if (remote || (_store.sessionOnly && draft.enabled && key.isNotEmpty)) {
        final beforeConfirmation = _store.revision;
        final accepted = await _confirmProvider(
          endpoint,
          draft,
          action: action,
          referenceRange: _referenceRange(bounds, unit),
        );
        if (!mounted) return;
        _discardKeyDraft();
        if (!accepted) return;
        if (beforeConfirmation != _store.revision) {
          _showStatus(_AiStatusKind.providerChanged);
          return;
        }
      }
      final revision = await _store.saveSettings(draft, apiKey: key);
      if (!mounted || revision != _store.revision) return;
      // Also discard undo history when a blank draft reuses an existing key.
      if (!remote && (!_store.sessionOnly || key.isEmpty)) _discardKeyDraft();
      final hasKey = await _store.hasApiKey();
      if (!mounted || revision != _store.revision) return;
      setState(() {
        _settings = _store.loadSettings();
        _hasKey = hasKey;
        _needsReentry = false;
      });
      if (!remote) {
        _showStatus(
          _store.sessionOnly && hasKey
              ? _AiStatusKind.sessionSaved
              : _AiStatusKind.saved,
        );
      } else if (!_settings.enabled || !hasKey) {
        _showStatus(_AiStatusKind.addApiKeyBeforeTesting);
      } else if (action == _AiAction.testConnection) {
        await _testConnection(revision);
      } else {
        await _generateNow(revision, readings, unit, bounds, end);
      }
    } catch (_) {
      _showStatus(_AiStatusKind.saveFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _testConnection(int revision) async {
    bool active() => mounted && revision == _store.revision;
    _showStatus(_AiStatusKind.testing);
    try {
      final connected = await AiController.testConnection(
        store: _store,
        transport: widget.transport,
        isActive: active,
      );
      if (!active()) return;
      _showStatus(
        connected ? _AiStatusKind.connected : _AiStatusKind.testFailed,
      );
    } catch (_) {
      if (active()) _showStatus(_AiStatusKind.testFailed);
    }
  }

  Future<void> _generateNow(
    int revision,
    List<CgmReading> readings,
    GlucoseUnit unit,
    GlucoseRangeBounds bounds,
    DateTime end,
  ) async {
    _showStatus(_AiStatusKind.generating);
    try {
      final repo = await widget.openRepository();
      try {
        if (!mounted || revision != _store.revision) return;
        final controller = AiController(
          store: _store,
          repository: repo,
          transport: widget.transport,
          isActive: () => mounted && revision == _store.revision,
        );
        final service = await controller.buildInsightService();
        if (!mounted || revision != _store.revision) return;
        final result = await service.generateVerifiedSummary(
          readings: readings,
          windowStart: end.subtract(const Duration(hours: 24)),
          windowEnd: end,
          unit: unit,
          bounds: bounds,
        );
        if (!mounted || revision != _store.revision) return;
        setState(() {
          _status = result == null
              ? const _AiStatus(_AiStatusKind.aiDisabledOrNoKey)
              : _AiStatus(_AiStatusKind.generatedAndSaved, summary: result);
        });
      } finally {
        await repo.close();
      }
    } catch (_) {
      _showStatus(_AiStatusKind.couldNotGenerateAiInsight);
    }
  }

  void _toggle(bool value) {
    setState(() {
      _settings = _settings.copyWith(enabled: value);
      _status = null;
    });
    if (!value && _store.sessionOnly) {
      // A reopened pane can predate completion of another pane's save.
      // Revoke even when this pane hasn't seen the key yet.
      unawaited(_clearKey());
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final session = _store.sessionOnly;
    if (_loadFailed) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(l10n.aiStorageFailed),
        ),
      );
    }
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    final controls = <Widget>[
      SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: Text(l10n.enableCloudAi),
        subtitle: Text(l10n.cloudAiDisabledByDefault),
        value: _settings.enabled,
        onChanged: _busy ? null : _toggle,
      ),
      if (!session || _settings.enabled) ...[
        const SizedBox(height: 12),
        TextField(
          controller: _baseUrlController,
          onChanged: _providerEdited,
          enabled: !_busy,
          decoration: InputDecoration(
            labelText: l10n.apiBaseUrl,
            hintText: 'https://api.openai.com/v1',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _modelController,
          onChanged: _providerEdited,
          enabled: !_busy,
          decoration: InputDecoration(
            labelText: l10n.aiModel,
            hintText: 'gpt-4o-mini',
          ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<AiAuthScheme>(
          initialValue: _settings.authScheme,
          isExpanded: true,
          decoration: InputDecoration(labelText: l10n.authScheme),
          items: <DropdownMenuItem<AiAuthScheme>>[
            DropdownMenuItem(
              value: AiAuthScheme.bearer,
              child: Text(l10n.authSchemeBearer),
            ),
            DropdownMenuItem(
              value: AiAuthScheme.xApiKey,
              child: Text(l10n.authSchemeXApiKey),
            ),
          ],
          onChanged: _busy
              ? null
              : (value) => setState(() {
                  _settings = _settings.copyWith(authScheme: value);
                  _status = null;
                }),
        ),
        const SizedBox(height: 12),
        TextField(
          key: ValueKey(_keyFieldRevision),
          controller: _apiKeyController,
          onChanged: _providerEdited,
          enabled: !_busy,
          obscureText: true,
          enableIMEPersonalizedLearning: false,
          autofillHints: null,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
            labelText: session ? l10n.aiSessionKey : l10n.apiKeyStoredSecurely,
            hintText: _hasKey
                ? session
                      ? '••••••••'
                      : l10n.apiKeySavedMask
                : l10n.pasteApiKey,
            helperMaxLines: 5,
            helperText: session
                ? _hasKey
                      ? l10n.aiSessionKeyActive
                      : l10n.aiSessionKeyHint
                : _hasKey
                ? l10n.apiKeySavedHint
                : l10n.apiKeyPlainTextHint,
          ),
        ),
        const SizedBox(height: 16),

        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              FilledButton(
                onPressed: _busy ? null : () => _submit(_AiAction.save),
                child: Text(l10n.saveProvider),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(64, 40),
                ),
                onPressed: (_busy || !_settings.enabled)
                    ? null
                    : () => _submit(_AiAction.testConnection),
                icon: const Icon(Icons.science_outlined),
                label: Text(l10n.aiTestConnection),
              ),
              OutlinedButton(
                onPressed: (_busy || !_settings.enabled)
                    ? null
                    : () => _submit(_AiAction.generate),
                child: Text(l10n.aiGenerateSummary),
              ),
              if (_hasKey || _needsReentry)
                TextButton(
                  onPressed: _busy ? null : _clearKey,
                  child: Text(l10n.removeKey),
                ),
            ],
          ),
        ),
      ],
      if (_status != null) ...[
        const SizedBox(height: 12),
        Semantics(
          liveRegion: true,
          child: Text(
            _status!.text(context),
            style: theme.textTheme.bodyMedium,
          ),
        ),
        if (_status!.summary case final summary?)
          _SummaryEvidence(summary: summary),
      ],
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        if (session) ...[
          Text(l10n.customCloudProvider, style: theme.textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(
            l10n.aiSessionPrivacy,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          ...controls,
        ] else ...[
          Text(
            l10n.aiInsights,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              l10n.aiWellnessPrivacyNotice,
              style: theme.textTheme.bodySmall,
            ),
          ),
          const SizedBox(height: 16),

          Card(
            margin: EdgeInsets.zero,
            child: ExpansionTile(
              key: const ValueKey<String>('advancedCloudAiProvider'),
              leading: const Icon(Icons.cloud_outlined),
              title: Text(
                l10n.customCloudProvider,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(l10n.advancedSendsAggregatesOffDevice),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
              children: controls,
            ),
          ),
        ],
      ],
    );
  }
}

String _referenceRange(GlucoseRangeBounds bounds, GlucoseUnit unit) {
  final canonical = GlucoseSummary.referenceLabel(bounds);
  if (unit == GlucoseUnit.mgdl) return canonical;
  final display = DisplayPreferences(
    unit: unit,
    targetLowMgdl: bounds.lowMgdl,
    targetHighMgdl: bounds.highMgdl,
  );
  return '${display.targetLabel} ${unit.label} ($canonical)';
}

class _SummaryEvidence extends StatelessWidget {
  const _SummaryEvidence({required this.summary});

  final AiSummaryResult summary;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    String label(AiSummaryMetric metric) => switch (metric) {
      AiSummaryMetric.average => l10n.aiSummaryAverage,
      AiSummaryMetric.range => l10n.aiSummaryRange,
      AiSummaryMetric.spread => l10n.aiSummarySpread,
      AiSummaryMetric.inRange => l10n.trendsReadingsInRange,
    };
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${l10n.referenceRange} · ${context.localizeDecimal(_referenceRange(summary.bounds, summary.unit))}',
            ),
            Text(
              l10n.readingCount(summary.readingCount),
              style: theme.textTheme.labelLarge,
            ),
            for (final entry in summary.highlights.entries) ...[
              const SizedBox(height: 12),
              Text(label(entry.key)),
              Text(
                context.localizeDecimal(entry.value),
                style: theme.textTheme.titleMedium,
              ),
            ],
            const SizedBox(height: 12),
            Text(l10n.aiSummaryDisclaimer, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

enum _AiStatusKind {
  saved,
  sessionSaved,
  providerChanged,
  needsKey,
  invalidProvider,
  storageFailed,
  saveFailed,
  missingCoverage,
  apiKeyRemoved,
  addApiKeyBeforeTesting,
  testing,
  connected,
  testFailed,
  generating,
  aiDisabledOrNoKey,
  generatedAndSaved,
  couldNotGenerateAiInsight,
}

class _AiStatus {
  const _AiStatus(this.kind, {this.summary});

  final _AiStatusKind kind;
  final AiSummaryResult? summary;

  String text(BuildContext context) {
    final l10n = context.l10n;
    return switch (kind) {
      _AiStatusKind.saved => l10n.providerSettingsSaved,
      _AiStatusKind.sessionSaved => l10n.aiSessionSaved,
      _AiStatusKind.providerChanged => l10n.aiProviderChanged,
      _AiStatusKind.needsKey => l10n.aiNeedsKey,
      _AiStatusKind.invalidProvider => l10n.aiInvalidProvider,
      _AiStatusKind.storageFailed => l10n.aiStorageFailed,
      _AiStatusKind.saveFailed => l10n.aiSaveFailed,
      _AiStatusKind.missingCoverage => l10n.aiMissingCoverage,
      _AiStatusKind.apiKeyRemoved => l10n.apiKeyRemoved,
      _AiStatusKind.addApiKeyBeforeTesting => l10n.addApiKeyBeforeTesting,
      _AiStatusKind.testing => l10n.aiTesting,
      _AiStatusKind.connected => l10n.aiTestPassed,
      _AiStatusKind.testFailed => l10n.aiTestFailed,
      _AiStatusKind.generating => l10n.generatingAiInsight,
      _AiStatusKind.aiDisabledOrNoKey => l10n.aiDisabledOrNoKey,
      _AiStatusKind.generatedAndSaved => l10n.generatedAndSaved(
        l10n.aiSummaryTitle,
      ),
      _AiStatusKind.couldNotGenerateAiInsight => l10n.couldNotGenerateAiInsight,
    };
  }
}
