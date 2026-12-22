import 'package:cgm_aidex/cgm_aidex.dart';
import 'package:cgm_ble/cgm_ble.dart';
import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';

import 'app_localizations_extension.dart';
import 'glance_settings.dart';

enum _Phase { scan, connect, pair, services, updates, verify, setup, history }

/// A point-in-time summary. Discard the original snapshot and failure before
/// constructing the sheet, including any diagnostic code or free-form text.
@immutable
final class ConnectionDiagnostics {
  const ConnectionDiagnostics._(
    this._phase,
    this._failure, {
    bool unsupportedRevision = false,
  }) : _unsupportedRevision = unsupportedRevision;

  const ConnectionDiagnostics.scan(BleFailureKind failure)
    : this._(_Phase.scan, failure);

  final _Phase _phase;
  final BleFailureKind? _failure;
  final bool _unsupportedRevision;

  static ConnectionDiagnostics? fromSnapshot(CgmSessionSnapshot snapshot) {
    final metadata = snapshot.metadata;
    // A sensor move has its own recovery instructions. Never advise a retry.
    if (metadata.containsKey(cgmBondTransferStateMetadataKey) ||
        metadata.containsKey(cgmBondTransferDiagnosticMetadataKey)) {
      return null;
    }
    final stage = snapshot.stage;
    final stopped =
        stage == CgmSyncStage.error || stage == CgmSyncStage.disconnected;
    // A reconnect can retain the previous failure until the next packet.
    // Only use failure metadata while the session is actually stopped.
    if (stage == CgmSyncStage.connecting &&
        metadata.containsKey(bleFailureKindMetadataKey)) {
      return const ConnectionDiagnostics._(_Phase.connect, null);
    }
    final failure = stopped ? BleFailure.fromMetadata(metadata) : null;
    if (!stopped &&
        (stage == CgmSyncStage.syncing || snapshot.historySync.inProgress)) {
      return const ConnectionDiagnostics._(_Phase.history, null);
    }
    if (stage == CgmSyncStage.ready) return null;
    final phase = switch (metadata[aidexSetupPhaseMetadataKey]) {
      AidexSetupPhase.connect || AidexSetupPhase.reconnect => _Phase.connect,
      AidexSetupPhase.bond || AidexSetupPhase.vendorPair => _Phase.pair,
      AidexSetupPhase.discovery => _Phase.services,
      AidexSetupPhase.subscribe => _Phase.updates,
      AidexSetupPhase.identity => _Phase.verify,
      AidexSetupPhase.baseline ||
      AidexSetupPhase.activation ||
      AidexSetupPhase.finalization => _Phase.setup,
      _ => switch (failure?.operation) {
        BleOperation.scan => _Phase.scan,
        BleOperation.discoverServices => _Phase.services,
        BleOperation.subscribe => _Phase.updates,
        BleOperation.bond => _Phase.pair,
        _ => switch (stage) {
          CgmSyncStage.scanning => _Phase.scan,
          CgmSyncStage.bonding || CgmSyncStage.pairing => _Phase.pair,
          CgmSyncStage.activating => _Phase.setup,
          _ => _Phase.connect,
        },
      },
    };
    return ConnectionDiagnostics._(
      phase,
      failure?.kind ??
          switch (stage) {
            CgmSyncStage.disconnected => BleFailureKind.deviceDisconnected,
            CgmSyncStage.error => BleFailureKind.unexpected,
            _ => null,
          },
      unsupportedRevision:
          failure?.diagnosticCode == aidexUnsupportedRevisionCode,
    );
  }

  String _phaseLabel(AppLocalizations l) => switch (_phase) {
    _Phase.scan => l.diagnosticScan,
    _Phase.connect => l.diagnosticConnect,
    _Phase.pair => l.diagnosticPair,
    _Phase.services => l.diagnosticServices,
    _Phase.updates => l.diagnosticUpdates,
    _Phase.verify => l.diagnosticVerify,
    _Phase.setup => l.diagnosticSetup,
    _Phase.history => l.diagnosticHistory,
  };

  String _status(AppLocalizations l) => switch (_failure) {
    BleFailureKind.permissionRequired => l.bluetoothPermissionTitle,
    BleFailureKind.bluetoothOff => l.bluetoothOffTitle,
    BleFailureKind.bluetoothUnavailable => l.bluetoothUnavailableTitle,
    BleFailureKind.bondRejected => l.diagnosticPairIncomplete,
    BleFailureKind.bondTimedOut ||
    BleFailureKind.operationTimedOut => l.diagnosticTimeout,
    BleFailureKind.sensorPossiblyInUse => l.diagnosticInUse,
    BleFailureKind.deviceDisconnected => l.stageDisconnected,
    BleFailureKind.unexpected => l.diagnosticIncomplete,
    null => l.diagnosticWorking,
  };

  String _guidance(AppLocalizations l) => switch (_failure) {
    _ when _unsupportedRevision => l.sensorRevisionUnsupported,
    BleFailureKind.permissionRequired => l.diagnosticAllow,
    BleFailureKind.bluetoothOff ||
    BleFailureKind.bluetoothUnavailable => l.diagnosticEnable,
    BleFailureKind.bondRejected ||
    BleFailureKind.bondTimedOut ||
    BleFailureKind.sensorPossiblyInUse => l.diagnosticPairHelp,
    null => _phase == _Phase.pair ? l.diagnosticPairHelp : l.diagnosticWait,
    _ => _phase == _Phase.scan ? l.scanSensorHelp : l.diagnosticRetry,
  };

  String preview(AppLocalizations l) {
    final platform = kIsWeb
        ? 'Web'
        : switch (defaultTargetPlatform) {
            TargetPlatform.android => 'Android',
            TargetPlatform.iOS => 'iOS',
            TargetPlatform.macOS => 'macOS',
            TargetPlatform.windows => 'Windows',
            TargetPlatform.linux => 'Linux',
            TargetPlatform.fuchsia => 'Fuchsia',
          };
    return 'OpenGlucose $appBuildLabel · $platform\n'
        '${_phaseLabel(l)} · ${_status(l)}';
  }
}

class ConnectionDiagnosticsButton extends StatelessWidget {
  const ConnectionDiagnosticsButton(this.details, {super.key});

  final ConnectionDiagnostics details;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      icon: const Icon(Icons.troubleshoot_rounded),
      label: Text(context.l10n.connectionDiagnostics),
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        constraints: const BoxConstraints(maxWidth: 520),
        builder: (_) => _DiagnosticsSheet(details),
      ),
    );
  }
}

class _DiagnosticsSheet extends StatefulWidget {
  const _DiagnosticsSheet(this.details);
  final ConnectionDiagnostics details;

  @override
  State<_DiagnosticsSheet> createState() => _DiagnosticsSheetState();
}

class _DiagnosticsSheetState extends State<_DiagnosticsSheet> {
  bool? _copied;

  Future<void> _copy(String preview) async {
    try {
      await Clipboard.setData(ClipboardData(text: preview));
      if (mounted) setState(() => _copied = true);
    } on Object {
      // Clipboard access can fail. Never display platform error strings.
      if (mounted) setState(() => _copied = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final details = widget.details;
    final l = context.l10n;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final text = theme.textTheme;
    final preview = details.preview(l);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      l.connectionDiagnostics,
                      style: text.titleLarge,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l.close,
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              details._phaseLabel(l),
              style: text.labelLarge?.copyWith(color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: 4),
            Text(details._status(l), style: text.headlineSmall),
            const SizedBox(height: 8),
            Text(details._guidance(l), style: text.bodyLarge),
            const SizedBox(height: 24),
            Semantics(
              header: true,
              child: Text(l.diagnosticPreview, style: text.titleMedium),
            ),
            const SizedBox(height: 8),
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  preview,
                  style: text.bodyMedium?.copyWith(height: 1.5),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              l.diagnosticPrivacy,
              style: text.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            if (_copied == false) ...[
              Semantics(
                liveRegion: true,
                child: Text(
                  l.diagnosticCopyFailed,
                  style: text.bodyMedium?.copyWith(color: colors.error),
                ),
              ),
              const SizedBox(height: 10),
            ],
            FilledButton.icon(
              onPressed: () => _copy(preview),
              icon: Icon(
                _copied == true ? Icons.check_rounded : Icons.copy_rounded,
              ),
              label: Semantics(
                liveRegion: true,
                child: Text(
                  _copied == true ? l.diagnosticCopied : l.diagnosticCopy,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
