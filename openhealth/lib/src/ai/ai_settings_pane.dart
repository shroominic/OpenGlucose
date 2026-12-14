import 'dart:async';

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';

import '../app_localizations_extension.dart';
import '../persistence/health_store.dart';
import 'ai_controller.dart';
import 'ai_settings.dart';
import 'ai_settings_store.dart';
import 'http_transport.dart';

/// Provider setup is local. Only a user-initiated test can send a summary.
class AiSettingsPane extends StatefulWidget {
  const AiSettingsPane({
    super.key,
    required this.store,
    required this.recentReadings,
    this.unit = GlucoseUnit.mgdl,
    this.openRepository = openHealthRepository,
    this.transport,
  });

  final AiSettingsStore store;
  final Future<HealthRepository> Function() openRepository;
  final HttpAiTransport? transport;
  final List<CgmReading> recentReadings;
  final GlucoseUnit unit;

  @override
  State<AiSettingsPane> createState() => _AiSettingsPaneState();
}

class _AiSettingsPaneState extends State<AiSettingsPane> {
  AiSettingsStore get _store => widget.store;
  AiSettings _settings = const AiSettings();
  bool _hasKey = false;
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
    try {
      hasKey = await _store.hasApiKey();
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
      return;
    }
    if (!mounted) return;
    setState(() {
      _settings = settings;
      _hasKey = hasKey;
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

  Future<bool> _confirmSession(Uri endpoint, {required bool send}) async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) {
        final l10n = context.l10n;
        final theme = Theme.of(context);
        return AlertDialog(
          scrollable: true,
          constraints: const BoxConstraints(maxWidth: 540),
          title: Text(send ? l10n.aiSendTitle : l10n.aiSessionConfirm),
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(endpoint.origin, style: theme.textTheme.titleMedium),
              const SizedBox(height: 12),
              Text(l10n.aiSessionWarning),
              const SizedBox(height: 12),
              Text(send ? l10n.aiSendDetails : l10n.aiSessionLocal),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(send ? l10n.aiSendAction : l10n.aiSessionAccept),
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

  void _discardKeyDraft() {
    // A new EditableText also discards the old field's undo history.
    _apiKeyController.clear();
    _keyFieldRevision++;
  }

  Future<void> _clearKey() async {
    final hadKey = _hasKey;
    setState(() => _busy = true);
    _discardKeyDraft();
    try {
      await _store.deleteApiKey();
      if (!mounted) return;
      setState(() {
        _hasKey = false;
        if (_store.sessionOnly) _settings = _settings.copyWith(enabled: false);
        _status = hadKey ? const _AiStatus(_AiStatusKind.apiKeyRemoved) : null;
      });
    } catch (_) {
      _showStatus(_AiStatusKind.storageFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit({required bool send}) async {
    if (_busy) return;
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
        endpoint = _store.validateProvider(draft, key);
      } on AiGenerationException {
        _showStatus(_AiStatusKind.invalidProvider);
        return;
      } on FormatException {
        _showStatus(_AiStatusKind.invalidProvider);
        return;
      }
      if (_store.sessionOnly && draft.enabled) {
        if (key.isEmpty && !_store.canReuseKey(draft)) {
          _showStatus(
            _hasKey ? _AiStatusKind.providerChanged : _AiStatusKind.needsKey,
          );
          return;
        }
        if (send &&
            !GlucoseAnalytics.assessCoverage(
              widget.recentReadings,
              AnalyticsTimeframe.last24h,
            ).isSufficient) {
          _showStatus(_AiStatusKind.missingCoverage);
          return;
        }
        if (send || key.isNotEmpty) {
          final beforeConfirmation = _store.revision;
          final accepted = await _confirmSession(endpoint, send: send);
          if (!mounted) return;
          _discardKeyDraft();
          if (!accepted) return;
          if (beforeConfirmation != _store.revision) {
            _showStatus(_AiStatusKind.providerChanged);
            return;
          }
        }
      }
      final revision = await _store.saveSettings(draft, apiKey: key);
      if (!mounted || revision != _store.revision) return;
      // Also discard undo history when a blank draft reuses an existing key.
      if (!_store.sessionOnly || (!send && key.isEmpty)) _discardKeyDraft();
      final hasKey = await _store.hasApiKey();
      if (!mounted || revision != _store.revision) return;
      setState(() {
        _settings = _store.loadSettings();
        _hasKey = hasKey;
      });
      if (!send) {
        _showStatus(
          _store.sessionOnly && hasKey
              ? _AiStatusKind.sessionSaved
              : _AiStatusKind.saved,
        );
      } else if (!_settings.enabled || !hasKey) {
        _showStatus(_AiStatusKind.addApiKeyBeforeTesting);
      } else {
        await _generateNow(revision);
      }
    } catch (_) {
      _showStatus(_AiStatusKind.saveFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _generateNow(int revision) async {
    _showStatus(_AiStatusKind.generating);
    try {
      final repo = await widget.openRepository();
      try {
        if (!mounted || revision != _store.revision) return;
        final controller = AiController(
          store: _store,
          repository: repo,
          transport: widget.transport,
        );
        final insight = await controller.generateRecentInsight(
          readings: widget.recentReadings,
          unit: widget.unit,
        );
        if (!mounted) return;
        setState(() {
          _status = insight == null
              ? const _AiStatus(_AiStatusKind.aiDisabledOrNoKey)
              : _AiStatus(
                  _AiStatusKind.generatedAndSaved,
                  detail: insight.title,
                );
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
          enabled: !_busy,
          decoration: InputDecoration(
            labelText: l10n.apiBaseUrl,
            hintText: 'https://api.openai.com/v1',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _modelController,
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
              : (value) => setState(
                  () => _settings = _settings.copyWith(authScheme: value),
                ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: ValueKey(_keyFieldRevision),
          controller: _apiKeyController,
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
                onPressed: _busy ? null : () => _submit(send: false),
                child: Text(l10n.saveProvider),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(64, 40),
                ),
                onPressed: (_busy || !_settings.enabled)
                    ? null
                    : () => _submit(send: true),
                icon: const Icon(Icons.science_outlined),
                label: Text(l10n.testWithAggregates),
              ),
              if (_hasKey)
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
          Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              minTileHeight: 76,
              leading: const Icon(Icons.phone_iphone_rounded),
              title: Text(
                l10n.onDeviceModel,
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(l10n.onDeviceModelDescription),
              trailing: const _ComingSoonBadge(),
            ),
          ),
          const SizedBox(height: 12),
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

class _ComingSoonBadge extends StatelessWidget {
  const _ComingSoonBadge();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      key: const ValueKey<String>('comingSoonStatus'),
      label: context.l10n.onDeviceModelStatus(context.l10n.comingSoon),
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: Theme.of(context).colorScheme.outline),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Text(context.l10n.comingSoon),
          ),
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
  generating,
  aiDisabledOrNoKey,
  generatedAndSaved,
  couldNotGenerateAiInsight,
}

class _AiStatus {
  const _AiStatus(this.kind, {this.detail});

  final _AiStatusKind kind;
  final String? detail;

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
      _AiStatusKind.generating => l10n.generatingAiInsight,
      _AiStatusKind.aiDisabledOrNoKey => l10n.aiDisabledOrNoKey,
      _AiStatusKind.generatedAndSaved => l10n.generatedAndSaved(detail ?? ''),
      _AiStatusKind.couldNotGenerateAiInsight => l10n.couldNotGenerateAiInsight,
    };
  }
}
