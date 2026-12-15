import 'dart:async';

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app_controller.dart';
import 'app_localizations_extension.dart';
import 'session_presentation.dart';

const _dialogSize = BoxConstraints(minWidth: 280, maxWidth: 540);

/// Keep the route's context for dialogs. On a successful move the active
/// sensor pane is replaced before the destination instructions are shown.
Widget buildSensorConnectionActions(
  BuildContext context,
  CgmAppController controller,
  CgmSessionSnapshot snapshot,
) {
  final l = context.l10n;
  final busy = controller.bondTransferInFlight;
  final supportedHost =
      defaultTargetPlatform == TargetPlatform.android || _appleHost;
  final canMove =
      supportedHost && (controller.canMoveSensorToAnotherPhone || busy);
  final unavailable = !supportedHost
      ? l.moveDeviceUnsupported
      : snapshot.stage == CgmSyncStage.ready
      ? l.moveUnsupported
      : l.moveConnectFirst;
  final sample = controller.isMockDriver;
  return Card(
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        _ConnectionAction(
          buttonKey: 'disconnectSensorButton',
          icon: Icons.bluetooth_disabled_rounded,
          title: l.disconnect,
          description: sample ? null : l.disconnectSummary,
          onPressed: busy
              ? null
              : () => unawaited(confirmSensorDisconnect(context, controller)),
        ),
        if (!sample && !kIsWeb) ...[
          const Divider(height: 1, indent: 56),
          _ConnectionAction(
            buttonKey: canMove
                ? 'moveSensorToAnotherPhoneButton'
                : 'sensorMoveGuideButton',
            icon: Icons.link_off_rounded,
            title: l.moveSensorToAnotherPhone,
            description: busy
                ? l.sensorMoveBusy
                : canMove
                ? l.moveSensorSummary
                : unavailable,
            onPressed: busy
                ? null
                : canMove
                ? () => unawaited(_confirmMove(context, controller))
                : () => unawaited(_showSteps(context, reason: unavailable)),
          ),
        ],
      ],
    ),
  );
}

bool get _appleHost =>
    defaultTargetPlatform == TargetPlatform.macOS ||
    defaultTargetPlatform == TargetPlatform.iOS;

class _ConnectionAction extends StatelessWidget {
  const _ConnectionAction({
    required this.buttonKey,
    required this.icon,
    required this.title,
    required this.description,
    required this.onPressed,
  });

  final String buttonKey;
  final IconData icon;
  final String title;
  final String? description;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FilledButton(
      key: ValueKey(buttonKey),
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        backgroundColor: Colors.transparent,
        disabledBackgroundColor: Colors.transparent,
        foregroundColor: theme.colorScheme.onSurface,
        shape: const RoundedRectangleBorder(),
      ),
      onPressed: onPressed,
      child: Row(
        children: [
          Icon(icon, size: 22),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                if (description case final detail?) ...[
                  const SizedBox(height: 3),
                  Text(
                    detail,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            onPressed == null
                ? Icons.hourglass_top_rounded
                : Icons.chevron_right_rounded,
            size: 20,
          ),
        ],
      ),
    );
  }
}

bool _sessionUnchanged(
  BuildContext context,
  CgmAppController controller,
  int? generation,
) {
  if (generation != null &&
      generation == controller.sensorSessionGeneration &&
      !controller.bondTransferInFlight) {
    return true;
  }
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(context.l10n.sensorSessionChanged)),
  );
  return false;
}

Future<void> confirmSensorDisconnect(
  BuildContext context,
  CgmAppController controller, {
  bool chooseAnother = false,
}) async {
  final generation = controller.sensorSessionGeneration;
  final l = context.l10n;
  if (!controller.isMockDriver) {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        constraints: _dialogSize,
        scrollable: true,
        title: Text(
          chooseAnother ? l.chooseAnotherSensor : l.disconnectSensorQuestion,
        ),
        content: Text(l.disconnectSensorDescription),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text(l.cancel),
          ),
          FilledButton(
            key: const ValueKey('confirmDisconnectSensorButton'),
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(chooseAnother ? l.chooseAnotherSensor : l.disconnect),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
  }
  if (!_sessionUnchanged(context, controller, generation)) return;
  if (chooseAnother) {
    await controller.chooseAnotherSensor();
  } else {
    await controller.disconnect();
  }
  if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) return;
  if (controller.snapshot != null) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(controller.lastError ?? l.sessionCleanupFailed)),
    );
  } else if (!chooseAnother) {
    Navigator.pop(context);
  }
}

Future<void> _confirmMove(
  BuildContext context,
  CgmAppController controller,
) async {
  final generation = controller.sensorSessionGeneration;
  final l = context.l10n;
  final sensor = controller.snapshot?.sensor;
  if (sensor == null) return;
  CgmBondTransferPlan plan;
  try {
    plan = await controller.inspectSensorTransfer();
  } catch (error) {
    if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) return;
    final message = error is CgmBondTransferException
        ? userMessageForBondTransferFailure(
            error,
            language: context.appLanguage,
          )
        : l.sensorCannotMoveSafely;
    if (error is CgmBondTransferException &&
        error.outcome == CgmBondTransferOutcome.notStarted &&
        const {
          CgmBondTransferFailureKind.unsupportedPlatform,
          CgmBondTransferFailureKind.serviceUnavailable,
          CgmBondTransferFailureKind.featureUnavailable,
          CgmBondTransferFailureKind.featureMalformed,
          CgmBondTransferFailureKind.authorizationCodeRequired,
          CgmBondTransferFailureKind.procedureUnsupported,
        }.contains(error.kind)) {
      await _showSteps(context, reason: message);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
    return;
  }
  if (!context.mounted ||
      ModalRoute.of(context)?.isCurrent != true ||
      !_sessionUnchanged(context, controller, generation)) {
    controller.cancelSensorTransferInspection(generation);
    return;
  }
  // Never show an automatic local cleanup promise on CoreBluetooth, even if
  // a newly added driver accidentally returns a plan for another platform.
  if (plan.requiresManualCleanup != _appleHost) {
    controller.cancelSensorTransferInspection(generation);
    await _showSteps(context, reason: l.moveDeviceUnsupported);
    return;
  }
  final all = plan.removesAllLeBonds;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      constraints: _dialogSize,
      scrollable: true,
      title: Text(
        all ? l.removeAllSensorPhoneBonds : l.moveSensorToAnotherPhoneQuestion,
      ),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            all
                ? l.removeAllSensorPhoneBondsDescription
                : plan.requiresManualCleanup
                ? l.unpairAppleDescription
                : l.moveSensorToAnotherPhoneDescription,
          ),
          const SizedBox(height: 12),
          Text(l.moveHistoryLocal),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog),
          child: Text(l.cancel),
        ),
        FilledButton(
          key: const ValueKey('confirmMoveSensorButton'),
          onPressed: () => Navigator.pop(dialog, true),
          child: Text(all ? l.removeAllSensorPairings : l.moveSensor),
        ),
      ],
    ),
  );
  if (confirmed != true ||
      !context.mounted ||
      ModalRoute.of(context)?.isCurrent != true ||
      !_sessionUnchanged(context, controller, generation)) {
    controller.cancelSensorTransferInspection(generation);
    return;
  }
  try {
    await controller.moveSensorToAnotherPhone(plan);
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(controller.lastError ?? l.sensorTransferStopped),
        ),
      );
    }
    return;
  }
  if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) return;
  final checked = await _showSteps(
    context,
    reason: null,
    manualCleanup: plan.requiresManualCleanup,
  );
  if (plan.requiresManualCleanup && checked == true) {
    try {
      await controller.acknowledgeInterruptedSensorTransfer(sensor);
    } catch (_) {
      // Keep the recovery pane and marker. Never send a second command.
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.interruptedSensorMoveCouldNotClear)),
        );
      }
      return;
    }
  }
  if (context.mounted &&
      controller.snapshot == null &&
      ModalRoute.of(context)?.isCurrent == true) {
    Navigator.pop(context);
  }
}

/// Only offer destination setup after the sensor accepted and disconnected.
Future<bool?> _showSteps(
  BuildContext context, {
  required String? reason,
  bool manualCleanup = false,
}) {
  final l = context.l10n;
  final released = reason == null;
  final steps = [
    if (released && manualCleanup) l.unpairAppleCleanup,
    if (released) l.moveDestination,
    if (released) l.moveMatchSensor,
  ];
  return showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      constraints: _dialogSize,
      key: ValueKey(
        released ? 'sensorReleasedDialog' : 'sensorMoveGuideDialog',
      ),
      scrollable: true,
      title: Text(
        !released
            ? l.sensorMoveGuide
            : manualCleanup
            ? l.unpairAccepted
            : l.sensorReadyToPairAnotherPhone,
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (reason != null) Text(reason),
          for (final (index, step) in steps.indexed)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 12,
                    child: Text(
                      '${index + 1}',
                      style: Theme.of(dialog).textTheme.labelMedium,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(step)),
                ],
              ),
            ),
          if (released) ...[
            const SizedBox(height: 16),
            Text(
              l.moveHistoryLocal,
              style: Theme.of(dialog).textTheme.bodyMedium?.copyWith(
                color: Theme.of(dialog).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
      actions: [
        if (manualCleanup)
          TextButton(
            key: const ValueKey('deferUnpairCleanup'),
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(l.unpairCleanupLater),
          ),
        FilledButton(
          key: manualCleanup ? const ValueKey('confirmUnpairCleanup') : null,
          onPressed: () => Navigator.pop(dialog, true),
          child: Text(
            manualCleanup ? l.checkedBluetooth : (released ? l.done : l.close),
          ),
        ),
      ],
    ),
  );
}
