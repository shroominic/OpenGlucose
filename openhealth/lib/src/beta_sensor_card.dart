import 'dart:async';

import 'package:cgm_discovery/cgm_discovery.dart';
import 'package:flutter/material.dart';

import 'app_controller.dart';
import 'app_localizations_extension.dart';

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
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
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
          };
    final description = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.secondaryContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),
                child: Text(
                  l10n.betaLabel,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSecondaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            Text(
              'RSSI ${widget.rssi} dBm',
              style: theme.textTheme.labelMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          l10n.betaPossibleSensor(family.displayName),
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          family.canCheck ? l10n.betaServicesOnly : l10n.betaDiscoveryOnly,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.onSurfaceVariant,
            height: 1.35,
          ),
        ),
        if (feedback != null) ...[
          const SizedBox(height: 10),
          Semantics(
            liveRegion: true,
            child: Text(
              feedback,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: _result == BetaCheckResult.failed
                    ? colors.error
                    : colors.onSurface,
                fontWeight: FontWeight.w500,
                height: 1.35,
              ),
            ),
          ),
        ],
      ],
    );
    final action = OutlinedButton(
      onPressed: widget.busy || _pending ? null : () => unawaited(_check()),
      style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
      child: Text(
        _pending && _confirmed ? l10n.betaChecking : l10n.betaCheckConnection,
        textAlign: TextAlign.center,
      ),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (!_canCheck) return description;
            if (constraints.maxWidth >= 560 &&
                MediaQuery.textScalerOf(context).scale(14) <= 18) {
              return Row(
                children: [
                  Expanded(child: description),
                  const SizedBox(width: 20),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 224),
                    child: action,
                  ),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [description, const SizedBox(height: 14), action],
            );
          },
        ),
      ),
    );
  }
}
