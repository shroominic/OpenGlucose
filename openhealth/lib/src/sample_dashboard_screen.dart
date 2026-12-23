import 'dart:math' as math;

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';

import 'app_localizations_extension.dart';
import 'design_preferences.dart';
import 'display_preferences.dart';
import 'fasting/fasting_controller.dart';
import 'fasting/fasting_view.dart';
import 'glance_dashboard.dart';
import 'glance_display_settings.dart';
import 'glance_settings.dart';

/// Synthetic glucose and journal entries live only in this route. Design
/// preferences remain available without connecting a device or opening a store.
class SampleDashboardScreen extends StatefulWidget {
  SampleDashboardScreen({super.key, required this.preferences, DateTime? now})
    : _now = now ?? DateTime.now();

  final DisplayPreferences preferences;
  final DateTime _now;

  @override
  State<SampleDashboardScreen> createState() => _SampleDashboardScreenState();
}

class _SampleDashboardScreenState extends State<SampleDashboardScreen> {
  late final DateTime _now = widget._now;
  late DisplayPreferences _preferences = widget.preferences;
  late final List<CgmReading> _readings = _sampleReadings(_now);

  Future<void> _editRange() => showGlanceDisplaySettings(
    context,
    sample: true,
    initial: _preferences,
    onSave: (value) async {
      if (!mounted) return false;
      setState(() => _preferences = value);
      return true;
    },
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: GlanceDashboard(
          key: const ValueKey('sampleDashboard'),
          sample: true,
          clock: _now,
          preferences: _preferences,
          onEditRange: _editRange,
          readings: _readings,
          latest: _readings.last,
          onSettings: DesignScope.maybeOf(context) == null
              ? null
              : () => Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (context) => GlanceSettingsPage(
                      title: context.l10n.settings,
                      child: DesignPane(
                        header: GlanceSettingsGroup(
                          label: context.l10n.sampleDataNotSensor,
                          children: [
                            GlanceSettingsRow(
                              icon: Icons.show_chart_rounded,
                              title: context.l10n.glucoseAndDisplay,
                              onTap: _editRange,
                            ),
                            if (FastingScope.maybeOf(context) != null)
                              fastingSettingsRow(
                                context,
                                limit:
                                    '${context.localizeDecimal(_preferences.targetHighLabel)} ${_preferences.unit.label}',
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  static List<CgmReading> _sampleReadings(DateTime now) {
    final end = DateTime.fromMillisecondsSinceEpoch(
      now.millisecondsSinceEpoch - now.millisecondsSinceEpoch % 60000,
    );
    const interval = Duration(minutes: 5);
    const count = 14 * 24 * 12;
    return List<CgmReading>.generate(count, (index) {
      final minutesAgo = (count - index - 1) * interval.inMinutes;
      final timestamp = end.subtract(Duration(minutes: minutesAgo));
      final minuteOfDay = timestamp.hour * 60 + timestamp.minute;
      final dailyWave = math.sin((minuteOfDay / 1440) * math.pi * 2) * 8;
      final slowWave = math.sin((index / 90) * math.pi * 2) * 5;
      final breakfast = _mealRise(minuteOfDay, 8 * 60 + 15, 33);
      final lunch = _mealRise(minuteOfDay, 13 * 60, 24);
      final dinner = _mealRise(minuteOfDay, 19 * 60 + 15, 38);
      // A reproducible meal and walk in the latest window make the
      // event overlays visible whatever time the preview is opened.
      final recent = math.exp(-math.pow((minutesAgo - 87) / 30, 2)) * 68;
      final value =
          98 + dailyWave + slowWave + breakfast + lunch + dinner + recent;
      return CgmReading(
        valueMgdl: value.clamp(68, 185).toDouble(),
        source: CgmRecordSource.vendor,
        sensorMinute: index * interval.inMinutes,
        recordedAt: timestamp,
      );
    }, growable: false);
  }

  static double _mealRise(int minuteOfDay, int center, double amplitude) {
    final distance = (minuteOfDay - center).abs();
    final circularDistance = math.min(distance, 1440 - distance);
    return amplitude * math.exp(-math.pow(circularDistance / 75, 2));
  }
}
