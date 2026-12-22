import 'package:cgm_core/cgm_core.dart';
import 'package:cgm_signal/cgm_signal.dart' show SignalCleanup;
import 'package:flutter/material.dart';

import 'app_language_controller.dart';
import 'app_localizations_extension.dart';
import 'dashboard_chart_marks.dart';
import 'display_preferences.dart';
import 'glance_settings.dart';
import 'glance_theme.dart';

Future<void> showGlanceDisplaySettings(
  BuildContext context, {
  required DisplayPreferences initial,
  required Future<bool> Function(DisplayPreferences) onSave,
  bool sample = false,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute<void>(
    builder: (context) => GlanceSettingsPage(
      title: context.l10n.displaySettings,
      child: _DisplayEditor(initial: initial, onSave: onSave, sample: sample),
    ),
  ),
);

class _DisplayEditor extends StatefulWidget {
  const _DisplayEditor({
    required this.initial,
    required this.onSave,
    required this.sample,
  });
  final DisplayPreferences initial;
  final Future<bool> Function(DisplayPreferences) onSave;
  final bool sample;

  @override
  State<_DisplayEditor> createState() => _DisplayEditorState();
}

class _DisplayEditorState extends State<_DisplayEditor> {
  late DisplayPreferences _draft = widget.initial;
  final _low = TextEditingController();
  final _high = TextEditingController();
  AppLanguage? _fieldLanguage;
  bool _invalid = false;
  bool _saving = false;
  bool _saveFailed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final language = context.appLanguage;
    if (_fieldLanguage == language) return;
    _fill(previousLanguage: _fieldLanguage);
    _fieldLanguage = language;
  }

  @override
  void dispose() {
    _low.dispose();
    _high.dispose();
    super.dispose();
  }

  String _limit(double mgdl) =>
      _draft.formatReferenceValue(_draft.unit.convertFromMgdl(mgdl));

  void _fill({AppLanguage? previousLanguage}) {
    void fill(TextEditingController field, double mgdl) {
      final limit = _limit(mgdl);
      // A device language change must not overwrite an edit in progress.
      if (previousLanguage == null ||
          field.text == previousLanguage.localizeDecimal(limit)) {
        field.text = context.localizeDecimal(limit);
      }
    }

    fill(_low, _draft.targetLowMgdl);
    fill(_high, _draft.targetHighMgdl);
    if (previousLanguage == null) {
      _invalid = false;
      _saveFailed = false;
    }
  }

  // A formatted value is lossy. Switching units, changing the chart or
  // editing only the other limit must leave the original mg/dL value intact.
  double? _parse(String text, double original) {
    final normalized = text.trim().replaceAll(',', '.');
    if (normalized == _limit(original)) return original;
    if (!RegExp(
      r'^(?:\d{1,6}(?:\.\d{0,2})?|\.\d{1,2})$',
    ).hasMatch(normalized)) {
      return null;
    }
    final value = double.tryParse(normalized);
    if (value == null) return null;
    final mgdl = _draft.unit == GlucoseUnit.mgdl ? value : value * 18;
    return mgdl.isFinite && mgdl > 0 ? mgdl : null;
  }

  DisplayPreferences? _readFields() {
    final low = _parse(_low.text, _draft.targetLowMgdl);
    final high = _parse(_high.text, _draft.targetHighMgdl);
    if (low == null || high == null || high <= low) return null;
    return _draft.copyWith(targetLowMgdl: low, targetHighMgdl: high);
  }

  Future<void> _save() async {
    final result = _readFields();
    if (result == null) {
      setState(() => _invalid = true);
      return;
    }
    setState(() => _saving = true);
    final saved = await widget.onSave(result);
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _saving = false;
        _saveFailed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;

    final range = _readFields();
    Widget heading(String title) =>
        Text(title, style: theme.textTheme.titleMedium);
    Widget limit(TextEditingController controller, String label) => TextField(
      key: ValueKey(controller == _low ? 'referenceLow' : 'referenceHigh'),
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: controller == _low
          ? TextInputAction.next
          : TextInputAction.done,
      decoration: InputDecoration(
        labelText: label,
        suffixText: _draft.unit.label,
      ),
      onChanged: (_) => setState(() {
        _saveFailed = false;
        if (_invalid) _invalid = _readFields() == null;
      }),
    );
    return PopScope(
      canPop: !_saving,
      child: AbsorbPointer(
        absorbing: _saving,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.sample) ...[
                Text(
                  l.sampleDisplayNote,
                  style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                ),
                const SizedBox(height: 18),
              ],
              heading(l.unit),
              const SizedBox(height: 10),
              GlanceSegments<GlucoseUnit>(
                values: {
                  for (final unit in GlucoseUnit.values) unit: unit.label,
                },
                selected: _draft.unit,
                onChanged: (unit) {
                  if (unit == _draft.unit) return;
                  setState(() {
                    final next = _readFields();
                    if (next == null) {
                      _invalid = true;
                      return;
                    }
                    _draft = next.copyWith(unit: unit);
                    _fill();
                  });
                },
              ),
              const SizedBox(height: 18),
              OverflowBar(
                alignment: MainAxisAlignment.spaceBetween,
                children: [
                  heading(l.referenceRange),
                  TextButton(
                    onPressed: () => setState(() {
                      _draft = _draft.copyWith(
                        targetLowMgdl: DisplayPreferences.defaultTargetLowMgdl,
                        targetHighMgdl:
                            DisplayPreferences.defaultTargetHighMgdl,
                      );
                      _fill();
                    }),
                    child: Text(l.referenceReset),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, box) {
                  final fields = [
                    limit(_low, l.referenceLow),
                    limit(_high, l.referenceHigh),
                  ];
                  if (box.maxWidth <
                      MediaQuery.textScalerOf(context).scale(330)) {
                    return Column(spacing: 16, children: fields);
                  }
                  return Row(
                    spacing: 14,
                    children: [
                      for (final field in fields) Expanded(child: field),
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),
              if (_invalid)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    l.targetRangeInvalid,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                )
              else
                Row(
                  children: [
                    Icon(Icons.horizontal_rule_rounded, color: muted, size: 22),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        range == null
                            ? '—'
                            : '${context.localizeDecimal(range.targetLabel)} ${range.unit.label}',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: muted,
                        ),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 18),
              heading(l.chartStyle),
              const SizedBox(height: 10),
              GlanceSegments<ChartStyle>(
                values: {
                  ChartStyle.line: l.line,
                  ChartStyle.dots: l.dots,
                  ChartStyle.candles: l.candles,
                },
                selected: _draft.chartStyle,
                illustration: (style) => CustomPaint(
                  size: const Size(58, 22),
                  painter: _StyleIllustration(
                    style,
                    style == _draft.chartStyle
                        ? theme.colorScheme.onSurface
                        : muted,
                  ),
                ),
                onChanged: (style) =>
                    setState(() => _draft = _draft.copyWith(chartStyle: style)),
              ),
              const SizedBox(height: 10),
              Semantics(
                liveRegion: true,
                child: Text(
                  switch (_draft.chartStyle) {
                    ChartStyle.line => l.chartLineHint,
                    ChartStyle.dots => l.chartDotsHint,
                    ChartStyle.candles => l.chartCandlesHint,
                  },
                  style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                ),
              ),
              const SizedBox(height: 18),
              heading(l.signalCleanupTitle),
              const SizedBox(height: 10),
              GlanceSegments<SignalCleanup>(
                key: const ValueKey('signalCleanup'),
                values: {
                  SignalCleanup.off: l.signalCleanupOff,
                  SignalCleanup.spikes: l.signalCleanupSpikes,
                  SignalCleanup.smooth: l.signalCleanupSmooth,
                },
                selected: _draft.signalCleanup,
                onChanged: (mode) => setState(
                  () => _draft = _draft.copyWith(signalCleanup: mode),
                ),
              ),
              const SizedBox(height: 10),
              Semantics(
                liveRegion: true,
                child: Text(
                  _draft.signalCleanup != SignalCleanup.off &&
                          _draft.chartStyle == ChartStyle.candles
                      ? l.signalCleanupCandles
                      : switch (_draft.signalCleanup) {
                          SignalCleanup.off => l.signalCleanupOffHint,
                          SignalCleanup.spikes => l.signalCleanupSpikesHint,
                          SignalCleanup.smooth => l.signalCleanupSmoothHint,
                        },
                  style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                ),
              ),
              const SizedBox(height: 18),
              if (_saveFailed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      l.displaySaveError,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ),
                ),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(l.saveSettings),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StyleIllustration extends CustomPainter {
  const _StyleIllustration(this.style, this.color);

  final ChartStyle style;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // The three icons follow the same shape, independent of sensor data.
    final wave = Path()
      ..moveTo(2, 17)
      ..cubicTo(13, 17, 14, 4, 24, 4)
      ..cubicTo(34, 4, 35, 15, 44, 15)
      ..quadraticBezierTo(50, 15, 56, 8);
    final ink = Paint()..color = color;
    canvas.save();
    canvas.scale(size.width / 58, size.height / 22);
    switch (style) {
      case ChartStyle.line:
        canvas.drawPath(
          wave,
          ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.3
            ..strokeCap = StrokeCap.round,
        );
      case ChartStyle.dots:
        final curve = wave.computeMetrics().first;
        for (var i = 0; i <= 10; i++) {
          final dot = curve.getTangentForOffset(curve.length * i / 10)!;
          canvas.drawCircle(dot.position, 1.8, ink);
        }
      case ChartStyle.candles:
        for (final (i, (start, end)) in const [
          (17.0, 13.0),
          (13.0, 6.0),
          (8.0, 4.0),
          (5.0, 12.0),
          (11.0, 16.0),
          (15.0, 9.0),
        ].indexed) {
          paintCandle(
            canvas,
            x: 4 + 10.0 * i,
            width: 5.5,
            openY: start,
            closeY: end,
            highY: (start < end ? start : end) - 3,
            lowY: (start > end ? start : end) + 3,
            color: color,
          );
        }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StyleIllustration oldDelegate) =>
      oldDelegate.style != style || oldDelegate.color != color;
}
