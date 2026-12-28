import 'package:flutter/material.dart';

import 'app_localizations_extension.dart';
import 'glance_theme.dart';

/// A coarse visual estimate from the latest advertisement, never a distance
/// or a way to select a device. Zero and sentinel readings have no strength.
class BluetoothSignal extends StatelessWidget {
  const BluetoothSignal({required this.rssi, super.key});

  final int rssi;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final colors = Theme.of(context).colorScheme;
    final bars = switch (rssi) {
      >= 0 || <= -127 => 0,
      >= -55 => 4,
      >= -70 => 3,
      >= -85 => 2,
      _ => 1,
    };
    final label = switch (bars) {
      4 => l.signalStrong,
      3 => l.signalGood,
      2 => l.signalFair,
      1 => l.signalWeak,
      _ => l.signalUnknown,
    };
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Semantics(
        label: label,
        image: true,
        child: SizedBox.square(
          dimension: 32,
          child: Center(
            child: bars == 0
                ? Icon(
                    Icons.signal_cellular_null_rounded,
                    size: 18,
                    color: colors.onSurfaceVariant,
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (int i = 0; i < 4; i++)
                        AnimatedContainer(
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 180),
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          width: 3,
                          height: 4 + 3.5 * i,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(2),
                            color: i < bars
                                ? colors.onSurface
                                : colors.outlineVariant,
                          ),
                        ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// A generic wearable, independent of manufacturer, model and market.
class SensorMark extends StatelessWidget {
  const SensorMark({this.size = 48, this.beta = false, super.key});

  final double size;
  final bool beta;

  @override
  Widget build(BuildContext context) {
    final ink = beta ? GlanceColors.sleep(context) : GlanceColors.good(context);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: ink.withValues(alpha: .11),
          borderRadius: BorderRadius.circular(size * .32),
        ),
        child: Transform.rotate(
          angle: -.5,
          child: Container(
            width: size * .53,
            height: size * .6,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: ink.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(size * .26),
              border: Border.all(color: ink, width: size * .035),
            ),
            child: Container(
              width: size * .34,
              height: size * .4,
              alignment: const Alignment(0, -.4),
              decoration: BoxDecoration(
                color: ink,
                borderRadius: BorderRadius.circular(size * .17),
              ),
              child: Container(
                width: size * .08,
                height: size * .08,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Theme.of(context).colorScheme.surface,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class NearbySensorCard extends StatelessWidget {
  const NearbySensorCard({
    required this.title,
    required this.rssi,
    this.action,
    this.detail,
    this.serial,
    this.feedback,
    this.beta = false,
    this.error = false,
    super.key,
  });

  final String title;
  final int rssi;
  final Widget? action;
  final String? detail;
  final String? serial;
  final String? feedback;
  final bool beta;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final colors = t.colorScheme;
    final muted = t.textTheme.bodyMedium?.copyWith(
      color: colors.onSurfaceVariant,
      height: 1.35,
    );
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: LayoutBuilder(
          builder: (context, box) {
            final wide =
                box.maxWidth >= 580 &&
                MediaQuery.textScalerOf(context).scale(14) <= 18;
            final small =
                box.maxWidth < 268 ||
                MediaQuery.textScalerOf(context).scale(14) > 21;
            final heading = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      title,
                      style: t.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (beta)
                      DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          color: colors.surfaceContainerHighest,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          child: Text(
                            context.l10n.betaLabel,
                            style: t.textTheme.labelMedium,
                          ),
                        ),
                      ),
                  ],
                ),
                if (serial case final number?) _SerialNumber(number),
                if (detail != null && (wide || !beta)) ...[
                  const SizedBox(height: 4),
                  Text(detail!, style: muted),
                ],
              ],
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    SensorMark(beta: beta, size: small ? 40 : 48),
                    if (!small) ...[
                      const SizedBox(width: 14),
                      Expanded(child: heading),
                      const SizedBox(width: 6),
                    ] else
                      const Spacer(),
                    BluetoothSignal(rssi: rssi),
                    if (wide && action != null) ...[
                      const SizedBox(width: 16),
                      SizedBox(
                        width: 174,
                        child: action,
                      ),
                    ],
                  ],
                ),
                if (small) ...[const SizedBox(height: 10), heading],
                if (!wide && beta && detail != null) ...[
                  const SizedBox(height: 10),
                  Text(detail!, style: muted),
                ],
                if (feedback != null) ...[
                  const SizedBox(height: 12),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      feedback!,
                      style: muted?.copyWith(
                        color: error ? colors.error : colors.onSurface,
                      ),
                    ),
                  ),
                ],
                if (!wide && action != null) ...[
                  const SizedBox(height: 16),
                  action!,
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Show only the ending in the list. Reveal a validated serial on request
/// and cover it again when the user switches apps or starts another search.
class _SerialNumber extends StatefulWidget {
  const _SerialNumber(this.number);
  final String number;

  @override
  State<_SerialNumber> createState() => _SerialNumberState();
}

class _SerialNumberState extends State<_SerialNumber> {
  bool _visible = false;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onInactive: () {
        if (_visible) setState(() => _visible = false);
      },
    );
  }

  @override
  void didUpdateWidget(_SerialNumber oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.number != oldWidget.number) _visible = false;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final number = widget.number;
    final shown = _visible
        ? number
        : '••••${number.substring(number.length - 4)}';
    return Tooltip(
      message: _visible ? l.sensorHideSerial : l.sensorShowSerial,
      child: InkWell(
        onTap: () => setState(() => _visible = !_visible),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  '${l.serial} $shown',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                _visible
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
