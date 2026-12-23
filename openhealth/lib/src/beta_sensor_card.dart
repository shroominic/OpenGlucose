import 'dart:async';

import 'package:cgm_discovery/cgm_discovery.dart';
import 'package:flutter/material.dart';

import 'app_controller.dart';
import 'app_localizations_extension.dart';
import 'nearby_sensor_card.dart';

/// A possible family match is never offered the normal connection action.
/// Only the family and signal strength reach the presentation layer.
class BetaSensorCard extends StatefulWidget {
  const BetaSensorCard({
    required this.family,
    required this.rssi,
    required this.busy,
    required this.multipleNearby,
    required this.onCheck,
    super.key,
  });

  final BetaSensorFamily family;
  final int rssi;
  final bool busy;
  final bool multipleNearby;
  final Future<BetaCheckResult> Function(Future<bool> Function() confirm)
  onCheck;

  @override
  State<BetaSensorCard> createState() => _BetaSensorCardState();
}

class _BetaSensorCardState extends State<BetaSensorCard>
    with AutomaticKeepAliveClientMixin {
  bool _pending = false;
  bool _confirmed = false;
  BetaCheckResult? _result;

  bool get _canCheck => widget.family.canCheck && !widget.multipleNearby;

  @override
  bool get wantKeepAlive => _pending || _result != null;

  Future<bool> _confirm() async {
    if (!mounted || !_canCheck) return false;
    final family = widget.family;
    final allowed = await showDialog<bool>(
      context: context,
      builder: (context) {
        final l10n = context.l10n;
        return AlertDialog(
          scrollable: true,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 24,
          ),
          constraints: const BoxConstraints(maxWidth: 440),
          title: Text(l10n.betaCheckTitle(family.displayName)),
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.betaCheckWarning),
              const SizedBox(height: 12),
              Text(l10n.betaCheckScope),
              const SizedBox(height: 12),
              Text(l10n.betaModelScope),
            ],
          ),
          actionsOverflowButtonSpacing: 8,
          actions: [
            TextButton(
              autofocus: true,
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.betaCheckConnection),
            ),
          ],
        );
      },
    );
    if (!mounted || !_canCheck || allowed != true) return false;
    setState(() => _confirmed = true);
    return true;
  }

  Future<void> _check() async {
    if (_pending || widget.busy || !_canCheck) return;
    setState(() {
      _pending = true;
      _confirmed = false;
      _result = null;
    });
    updateKeepAlive();
    BetaCheckResult result;
    try {
      result = await widget.onCheck(_confirm);
    } catch (_) {
      // Platform exceptions can include device identifiers.
      result = BetaCheckResult.failed;
    }
    if (!mounted) return;
    setState(() {
      _pending = false;
      _result = result == BetaCheckResult.cancelled ? null : result;
    });
    updateKeepAlive();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = context.l10n;
    final family = widget.family;
    final feedback = widget.multipleNearby && family.canCheck
        ? l10n.betaMultipleNearby
        : switch (_result) {
            BetaCheckResult.matched => l10n.betaCheckMatched,
            BetaCheckResult.mismatch => l10n.betaCheckMismatch,
            BetaCheckResult.failed => l10n.betaCheckFailed,
            BetaCheckResult.unavailable => l10n.betaCheckUnavailable,
            BetaCheckResult.cancelled || null => null,
            final result => l10n.betaModelReported(result.modelLabel!),
          };
    return NearbySensorCard(
      title: l10n.betaPossibleSensor(family.displayName),
      rssi: widget.rssi,
      beta: true,
      detail: family.canCheck ? l10n.betaServicesOnly : l10n.betaDiscoveryOnly,
      feedback: feedback,
      error: _result == BetaCheckResult.failed,
      action: !_canCheck
          ? null
          : OutlinedButton(
              onPressed: widget.busy || _pending
                  ? null
                  : () => unawaited(_check()),
              style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
              child: Text(
                _pending && _confirmed
                    ? l10n.betaChecking
                    : l10n.betaCheckConnection,
                textAlign: TextAlign.center,
              ),
            ),
    );
  }
}
