import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'app_localizations_extension.dart';
import 'app_controller.dart';
import 'health_chart_scope.dart';
import 'health_chart.dart';
import 'design_preferences.dart';
import 'health_chart_presentation.dart';
import 'healthkit_export.dart';
import 'journal/journal_view.dart';
import 'wear_glucose.dart';

/// Integrations tab of the settings sheet (TASK-016).
///
/// Reading chart context and exporting glucose have separate consent flows.
class IntegrationsSettingsPane extends StatelessWidget {
  const IntegrationsSettingsPane({
    super.key,
    required this.healthExport,
    required this.controller,
  });

  final HealthExportController healthExport;
  final CgmAppController controller;

  List<CgmReading> get _readings => controller.visibleHistory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final chart = HealthChartScope.maybeOf(context);
    final watch = WearGlucoseScope.maybeOf(context);
    final android =
        chart != null &&
        chart.isSupported &&
        chart.source == DataSource.healthConnect;
    return AnimatedBuilder(
      animation: Listenable.merge([healthExport, controller]),
      builder: (context, _) {
        return ListView(
          padding: const EdgeInsets.all(20),
          children: <Widget>[
            if (!android) ...[
              Text(l10n.integrations, style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
            ],
            Text(
              android ? l10n.healthConnectIntro : l10n.integrationsIntro,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (android && chart.readsAllowed)
              ExpansionTile(
                key: const PageStorageKey('samsungHealthHelp'),
                tilePadding: EdgeInsets.zero,
                shape: const Border(),
                collapsedShape: const Border(),
                leading: const Icon(Icons.watch_outlined),
                title: Text(l10n.samsungHealthTitle),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.samsungHealthSetup),
                  const SizedBox(height: 8),
                  Text(l10n.samsungHealthSync),
                ],
              ),
            const SizedBox(height: 8),
            if (chart != null && chart.isSupported && chart.readsAllowed) ...[
              _ChartContextCard(chart: chart, exporting: healthExport.busy),
              const SizedBox(height: 12),
            ],
            if (android && !chart.readsAllowed) Text(l10n.healthChartDemo),
            if (!android || (chart.readsAllowed && healthExport.writesAllowed))
              _GlucoseExportCard(
                android: android,
                healthExport: healthExport,
                chartBusy: chart?.busy ?? false,
                readingsCount: healthExport.pendingCount(_readings),
                onSyncNow: () => healthExport.syncNow(_readings),
              ),
            if (android &&
                chart.readsAllowed &&
                watch != null &&
                watch.supported)
              _WatchCard(watch: watch),
          ],
        );
      },
    );
  }
}

class _ChartContextCard extends StatelessWidget {
  const _ChartContextCard({required this.chart, required this.exporting});

  final HealthChartController chart;
  final bool exporting;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = context.l10n;
    final hasSelection = HealthChartKind.values.any(chart.enabled);
    final android = chart.source == DataSource.healthConnect;
    final busy = chart.busy || exporting;
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    String? statusText(HealthChartKind kind) {
      final last = chart.lastSyncedAt(kind);
      return switch (chart.status(kind)) {
        HealthChartStatus.off => null,
        HealthChartStatus.authorizing => l.healthChartAuthorizing,
        HealthChartStatus.authorizationTimeout =>
          l.healthChartAuthorizationTimeout,
        HealthChartStatus.loading => l.healthChartRefreshing,
        HealthChartStatus.ready =>
          last == null
              ? null
              : l.lastSyncedAt(
                  DateFormat.MMMd(
                    Localizations.localeOf(context).languageCode,
                  ).add_Hm().format(last.toLocal()),
                ),
        HealthChartStatus.empty => l.healthChartEmpty,
        HealthChartStatus.unavailable =>
          android ? l.healthConnectUnavailable : l.healthChartUnavailable,
        HealthChartStatus.denied => l.healthConnectDenied,
        HealthChartStatus.failed => l.healthChartFailed,
        HealthChartStatus.saveFailed => l.healthChartSaveFailed,
      };
    }

    Widget control(HealthChartKind kind) {
      final enabled = chart.enabled(kind);
      final text = statusText(kind);
      final subtitle = [
        if (kind == HealthChartKind.nutrition) l.healthChartFoodDetail,
        if (android && kind == HealthChartKind.basalEnergy)
          l.healthChartBasalEstimate,
        ?text,
      ].join('\n');
      return SwitchListTile.adaptive(
        key: ValueKey('health-chart-${kind.name}'),
        contentPadding: EdgeInsets.zero,
        title: Text(kind.label(context, chart.source)),
        subtitle: subtitle.isEmpty ? null : Text(subtitle, style: secondary),
        value: enabled,
        // An in-flight read must never prevent the user from withdrawing.
        onChanged: busy && !enabled
            ? null
            : (value) => chart.setEnabled(kind, enabled: value),
      );
    }

    Widget group(String title, List<HealthChartKind> kinds) {
      final selected = kinds.where(chart.enabled).length;
      final all = selected == kinds.length;
      return ExpansionTile(
        key: PageStorageKey(kinds.first),
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsetsDirectional.only(start: 12),
        shape: const Border(),
        leading: android
            ? null
            : Checkbox(
                key: ValueKey('health-group-${kinds.first.name}'),
                semanticLabel: title,
                tristate: true,
                value: all || selected == 0 ? all : null,
                onChanged: busy && !all
                    ? null
                    : (_) => chart.setSelection(kinds.toSet(), enabled: !all),
              ),
        title: Text(selected == 0 ? title : '$title · $selected'),
        children: kinds.map(control).toList(),
      );
    }

    final statuses = HealthChartKind.values.map(chart.status).toSet();
    final authorizing = statuses.contains(HealthChartStatus.authorizing);
    final allSelected = HealthChartKind.values.every(chart.enabled);
    const periods = [HealthChartKind.sleep, HealthChartKind.workout];
    const drinks = [HealthChartKind.water, HealthChartKind.caffeine];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.healthChartTitle, style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(
              android ? l.healthChartIntro : l.healthChartAppleIntro,
              style: secondary,
            ),
            if (android) ...[
              ...periods.map(control),
              control(HealthChartKind.nutrition),
              group(l.healthChartDrinks, drinks),
            ] else ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  if (!allSelected)
                    FilledButton.tonal(
                      onPressed: busy
                          ? null
                          : () => chart.setSelection(
                              HealthChartKind.values.toSet(),
                              enabled: true,
                            ),
                      child: Text(l.healthChartAllowAll),
                    ),
                  if (hasSelection || authorizing)
                    TextButton(
                      onPressed: () => chart.setSelection(
                        HealthChartKind.values.toSet(),
                        enabled: false,
                      ),
                      child: Text(l.healthChartTurnOffAll),
                    ),
                ],
              ),
              if (authorizing) Text(l.healthChartAuthorizing, style: secondary),
              // A failed sheet can affect every group. Show each problem once
              // while collapsed. The individual switches keep their details.
              if (statuses.contains(HealthChartStatus.authorizationTimeout))
                Text(l.healthChartAuthorizationTimeout, style: secondary),
              if (statuses.contains(HealthChartStatus.saveFailed))
                Text(l.healthChartSaveFailed, style: secondary),
              if (statuses.contains(HealthChartStatus.unavailable))
                Text(l.healthChartUnavailable, style: secondary),
              if (statuses.contains(HealthChartStatus.failed))
                Text(l.healthChartFailed, style: secondary),
              group(l.healthChartPeriods, periods),
              group(l.healthChartFoodDrinks, const [
                HealthChartKind.nutrition,
                ...drinks,
              ]),
            ],
            group(l.healthChartActivity, const [
              HealthChartKind.activeEnergy,
              HealthChartKind.basalEnergy,
              HealthChartKind.steps,
              HealthChartKind.distance,
              HealthChartKind.exerciseTime,
              HealthChartKind.flights,
            ]),
            group(l.healthChartBody, const [
              HealthChartKind.heartRate,
              HealthChartKind.restingHeartRate,
              HealthChartKind.heartRateVariability,
              HealthChartKind.respiratoryRate,
              HealthChartKind.oxygenSaturation,
              HealthChartKind.weight,
              HealthChartKind.bodyFat,
              HealthChartKind.mindful,
            ]),
            if (!android &&
                hasSelection &&
                HealthChartKind.values
                    .where(chart.enabled)
                    .every(
                      (kind) => chart.status(kind) == HealthChartStatus.empty,
                    ))
              Text(l.healthChartEmpty, style: secondary),
            if (!DesignScope.of(context).showEvents)
              Text(
                l.healthChartEventsHidden,
                style: theme.textTheme.bodyMedium,
              ),
            if (hasSelection)
              Wrap(
                children: [
                  TextButton.icon(
                    onPressed: busy ? null : chart.refresh,
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(l.healthChartRefresh),
                  ),
                  if (chart.events.isNotEmpty)
                    TextButton.icon(
                      onPressed: () => showJournalEvents(
                        context,
                        null,
                        chart.events,
                        eventColors: DesignScope.of(context).eventColors,
                      ),
                      icon: const Icon(Icons.list_rounded),
                      label: Text(l.healthChartRecords),
                    ),
                ],
              ),
            Text(
              android ? l.healthConnectPermissions : l.healthChartPermissions,
              style: secondary,
            ),
            if (android)
              TextButton.icon(
                icon: const Icon(Icons.open_in_new_rounded),
                label: Text(l.healthConnectOpen),
                onPressed: () async {
                  final opened = await chart.openSettings();
                  if (!opened && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(l.healthConnectUnavailable)),
                    );
                  }
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _WatchCard extends StatelessWidget {
  const _WatchCard({required this.watch});

  final WearGlucoseController watch;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final needsRetry = watch.status == WearGlucoseStatus.disableFailed;
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile.adaptive(
            key: const ValueKey('wearGlucoseEnabled'),
            title: Text(l.wearGlucoseTitle),
            value: watch.enabled,
            onChanged: watch.saving || needsRetry
                ? null
                : (value) => watch.setEnabled(value: value),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Text(
              l.wearGlucoseSetup,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          if (watch.enabled ||
              needsRetry ||
              watch.status == WearGlucoseStatus.failed)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(switch (watch.status) {
                    WearGlucoseStatus.waiting => l.wearGlucoseWaiting,
                    WearGlucoseStatus.sent => l.wearGlucoseSent,
                    WearGlucoseStatus.unavailable => l.wearGlucoseUnavailable,
                    WearGlucoseStatus.failed => l.wearGlucoseFailed,
                    WearGlucoseStatus.disableFailed =>
                      l.wearGlucoseDisableFailed,
                  }),
                  if (needsRetry)
                    TextButton(
                      onPressed: watch.saving
                          ? null
                          : () => watch.setEnabled(value: false),
                      child: Text(l.wearGlucoseRetryDisable),
                    ),
                  if (watch.enabled &&
                      watch.status == WearGlucoseStatus.unavailable)
                    TextButton(
                      onPressed: watch.retry,
                      child: Text(l.wearGlucoseRetry),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _GlucoseExportCard extends StatelessWidget {
  const _GlucoseExportCard({
    required this.android,
    required this.healthExport,
    required this.chartBusy,
    required this.readingsCount,
    required this.onSyncNow,
  });

  final HealthExportController healthExport;
  final bool android;
  final bool chartBusy;
  final int readingsCount;
  final Future<void> Function() onSyncNow;

  String _lastSyncedText(BuildContext context) {
    final l10n = context.l10n;
    final last = healthExport.lastSyncedAt;
    if (last == null) {
      return l10n.neverSynced;
    }
    final locale = Localizations.localeOf(context).languageCode;
    final formatted = DateFormat.MMMd(locale).add_Hm().format(last.toLocal());
    return l10n.lastSyncedAt(formatted);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final supported = healthExport.isSupported;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                  Icons.favorite_rounded,
                  color: theme.colorScheme.onSurface,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.healthGlucoseExport,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              android
                  ? l10n.healthConnectExportDescription
                  : l10n.appleHealthExportDescription,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            if (!supported)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  android
                      ? l10n.healthConnectUnavailable
                      : l10n.appleHealthOnlyOnIos,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              )
            else ...<Widget>[
              if (!healthExport.writesAllowed) ...<Widget>[
                Text(
                  l10n.appleHealthDisabledWithSimulatedData,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                key: const ValueKey('healthExportEnabled'),
                title: Text(
                  android
                      ? l10n.healthConnectExportTitle
                      : l10n.exportToAppleHealth,
                ),
                subtitle: Text(_lastSyncedText(context)),
                value: healthExport.enabled,
                onChanged:
                    healthExport.busy ||
                        !healthExport.writesAllowed ||
                        (chartBusy && !healthExport.enabled)
                    ? null
                    : (value) => healthExport.setEnabled(enabled: value),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  FilledButton.icon(
                    key: const ValueKey('healthExportSync'),
                    onPressed:
                        healthExport.busy ||
                            chartBusy ||
                            !healthExport.writesAllowed ||
                            !healthExport.enabled
                        ? null
                        : onSyncNow,
                    icon: healthExport.busy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.sync_rounded, size: 18),
                    label: Text(l10n.syncNow),
                  ),
                  Text(
                    l10n.readingCount(readingsCount),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              if (healthExport.statusMessage != null) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  _localizedHealthExportStatusMessage(
                    context,
                    healthExport.statusMessage!,
                    android: android,
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

String _localizedHealthExportStatusMessage(
  BuildContext context,
  String message, {
  required bool android,
}) {
  final l10n = context.l10n;
  const exactMessages = <String, _LocalizedHealthExportStatus>{
    'Health Connect export is unavailable in this mode.':
        _LocalizedHealthExportStatus.unavailableInThisMode,
    'Health Connect is unavailable.': _LocalizedHealthExportStatus.onlyOnIos,
    'Health Connect access was not granted.':
        _LocalizedHealthExportStatus.accessNotGranted,
    'Turn on Health Connect export before syncing.':
        _LocalizedHealthExportStatus.turnOnBeforeSyncing,
    'Apple Health export is unavailable in this mode.':
        _LocalizedHealthExportStatus.unavailableInThisMode,
    'Apple Health is only available on iOS.':
        _LocalizedHealthExportStatus.onlyOnIos,
    'Apple Health access was not granted.':
        _LocalizedHealthExportStatus.accessNotGranted,
    'Turn on Apple Health export before syncing.':
        _LocalizedHealthExportStatus.turnOnBeforeSyncing,
    'Already up to date.': _LocalizedHealthExportStatus.alreadyUpToDate,
    'Export failed.': _LocalizedHealthExportStatus.exportFailed,
    'HealthKit rejected a glucose sample.':
        _LocalizedHealthExportStatus.sampleRejected,
    'Apple Health could not save a glucose sample.':
        _LocalizedHealthExportStatus.couldNotSaveSample,
    'Apple Health export could not be completed.':
        _LocalizedHealthExportStatus.couldNotComplete,
    'Apple Health writes are disabled for this mode.':
        _LocalizedHealthExportStatus.writesDisabled,
  };
  final exact = exactMessages[message];
  if (exact != null) {
    if (android) {
      return switch (exact) {
        _LocalizedHealthExportStatus.onlyOnIos => l10n.healthConnectUnavailable,
        _LocalizedHealthExportStatus.accessNotGranted =>
          l10n.healthConnectGlucoseDenied,
        _LocalizedHealthExportStatus.turnOnBeforeSyncing =>
          l10n.healthConnectEnableFirst,
        _LocalizedHealthExportStatus.alreadyUpToDate =>
          l10n.appleHealthAlreadyUpToDate,
        _ => l10n.healthConnectGlucoseFailed,
      };
    }
    return switch (exact) {
      _LocalizedHealthExportStatus.unavailableInThisMode =>
        l10n.appleHealthExportUnavailableInThisMode,
      _LocalizedHealthExportStatus.onlyOnIos => l10n.appleHealthOnlyOnIos,
      _LocalizedHealthExportStatus.accessNotGranted =>
        l10n.appleHealthAccessNotGranted,
      _LocalizedHealthExportStatus.turnOnBeforeSyncing =>
        l10n.turnOnAppleHealthBeforeSyncing,
      _LocalizedHealthExportStatus.alreadyUpToDate =>
        l10n.appleHealthAlreadyUpToDate,
      _LocalizedHealthExportStatus.exportFailed => l10n.appleHealthExportFailed,
      _LocalizedHealthExportStatus.sampleRejected =>
        l10n.appleHealthSampleRejected,
      _LocalizedHealthExportStatus.couldNotSaveSample =>
        l10n.appleHealthCouldNotSaveSample,
      _LocalizedHealthExportStatus.couldNotComplete =>
        l10n.appleHealthExportCouldNotComplete,
      _LocalizedHealthExportStatus.writesDisabled =>
        l10n.appleHealthWritesDisabled,
    };
  }

  final completed = RegExp(
    r'^Synced (\d+) reading\(s\)\.$',
  ).firstMatch(message);
  if (completed != null) {
    return l10n.appleHealthSyncedReadings(int.parse(completed.group(1)!));
  }
  final partial = RegExp(
    r'^Synced (\d+) reading\(s\), then export stopped\.$',
  ).firstMatch(message);
  if (partial != null) {
    return l10n.appleHealthSyncPartial(int.parse(partial.group(1)!));
  }
  final partialWithReason = RegExp(
    r'^Synced (\d+) reading\(s\), then export stopped: (.+)$',
  ).firstMatch(message);
  if (partialWithReason != null) {
    return l10n.appleHealthSyncPartialWithReason(
      int.parse(partialWithReason.group(1)!),
      _localizedHealthExportStatusMessage(
        context,
        partialWithReason.group(2)!,
        android: android,
      ),
    );
  }
  // Do not surface an unexpected implementation message verbatim. It may be
  // untranslated or include provider details; known controller states above
  // retain their precise, localized recovery copy.
  return android
      ? l10n.healthConnectGlucoseFailed
      : l10n.appleHealthExportCouldNotComplete;
}

enum _LocalizedHealthExportStatus {
  unavailableInThisMode,
  onlyOnIos,
  accessNotGranted,
  turnOnBeforeSyncing,
  alreadyUpToDate,
  exportFailed,
  sampleRejected,
  couldNotSaveSample,
  couldNotComplete,
  writesDisabled,
}
