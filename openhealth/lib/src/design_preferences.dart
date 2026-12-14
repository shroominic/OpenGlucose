import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_localizations_extension.dart';
import 'glance_theme.dart';

enum DesignTextSize { standard, large, larger }

/// Presentation only. No glucose, journal or sensor data belongs here.
@immutable
class DesignPreferences {
  const DesignPreferences({
    this.mode = ThemeMode.system,
    this.size = DesignTextSize.standard,
    this.hours = 3,
    this.showRangeBand = true,
    this.showRangeColors = true,
    this.showEvents = true,
    this.eventColors = true,
  });

  final ThemeMode mode;
  final DesignTextSize size;
  final int hours;
  final bool showRangeBand;
  final bool showRangeColors;
  final bool showEvents;
  final bool eventColors;

  static const windows = [3, 6, 12, 24];

  DesignPreferences copyWith({
    ThemeMode? mode,
    DesignTextSize? size,
    int? hours,
    bool? showRangeBand,
    bool? showRangeColors,
    bool? showEvents,
    bool? eventColors,
  }) => DesignPreferences(
    mode: mode ?? this.mode,
    size: size ?? this.size,
    hours: hours ?? this.hours,
    showRangeBand: showRangeBand ?? this.showRangeBand,
    showRangeColors: showRangeColors ?? this.showRangeColors,
    showEvents: showEvents ?? this.showEvents,
    eventColors: eventColors ?? this.eventColors,
  );

  factory DesignPreferences.decode(Object? raw) {
    if (raw is! String) return const DesignPreferences();
    try {
      final data = jsonDecode(raw);
      if (data is! Map<String, dynamic>) return const DesignPreferences();
      final window = data['hours'];
      return DesignPreferences(
        mode:
            ThemeMode.values.where((m) => m.name == data['mode']).firstOrNull ??
            ThemeMode.system,
        size:
            DesignTextSize.values
                .where((s) => s.name == data['size'])
                .firstOrNull ??
            DesignTextSize.standard,
        hours: window is int && windows.contains(window) ? window : 3,
        showRangeBand: data['band'] != false,
        showRangeColors: data['rangeColors'] != false,
        showEvents: data['events'] != false,
        eventColors: data['eventColors'] != false,
      );
    } on FormatException {
      return const DesignPreferences();
    }
  }

  String encode() => jsonEncode({
    'mode': mode.name,
    'size': size.name,
    'hours': hours,
    'band': showRangeBand,
    'rangeColors': showRangeColors,
    'events': showEvents,
    'eventColors': eventColors,
  });
}

class DesignController extends ValueNotifier<DesignPreferences> {
  DesignController(this._store)
    : super(DesignPreferences.decode(_store.get(storageKey))) {
    _saved = value;
  }
  static const storageKey = 'openHealth.design.v1';
  final SharedPreferences _store;
  bool _closed = false;
  Future<void> _pending = Future<void>.value();
  late DesignPreferences _saved;

  Future<bool> save(DesignPreferences next) {
    // Queue writes in tap order. A failed write cannot undo a later change.
    value = next;
    final result = _pending.then((_) async {
      try {
        if (await _store.setString(storageKey, next.encode())) {
          _saved = next;
          return true;
        }
      } catch (_) {
        // The UI reports a generic error, never exception details.
      }
      if (!_closed && identical(value, next)) value = _saved;
      return false;
    });
    _pending = result.then((_) {});
    return result;
  }

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }
}

class DesignScope extends InheritedNotifier<DesignController> {
  const DesignScope({
    super.key,
    required DesignController controller,
    required super.child,
  }) : super(notifier: controller);
  static DesignController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DesignScope>()?.notifier;
  static DesignPreferences of(BuildContext context) =>
      maybeOf(context)?.value ?? const DesignPreferences();
}

/// Preserve iOS/Android accessibility scaling, including non-linear scaling.
class DesignTextScaler extends TextScaler {
  const DesignTextScaler(this.base, this.size);
  final TextScaler base;
  final DesignTextSize size;
  double get _factor => switch (size) {
    DesignTextSize.standard => 1,
    DesignTextSize.large => 1.12,
    DesignTextSize.larger => 1.25,
  };
  @override
  double scale(double fontSize) => base.scale(fontSize) * _factor;
  @override
  double get textScaleFactor => scale(14) / 14;
}

class GlanceAppearance extends StatelessWidget {
  const GlanceAppearance({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = DesignScope.maybeOf(context)!;
    final l = context.l10n;
    return Semantics(
      label: l.glanceMode,
      child: GlanceSegments<ThemeMode>(
        values: {
          ThemeMode.system: l.glanceSystem,
          ThemeMode.light: l.glanceLight,
          ThemeMode.dark: l.glanceDark,
        },
        selected: controller.value.mode,
        onChanged: (mode) async {
          final saved = await controller.save(
            controller.value.copyWith(mode: mode),
          );
          if (!saved && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(context.l10n.glanceSaveError)),
            );
          }
        },
      ),
    );
  }
}

class DesignPane extends StatelessWidget {
  const DesignPane({this.header, super.key});

  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final controller = DesignScope.maybeOf(context)!;
    final design = controller.value;
    final l = context.l10n;
    Future<void> update(DesignPreferences next) async {
      final saved = await controller.save(next);
      if (!saved && context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.glanceSaveError)));
      }
    }

    Widget heading(String label) => Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 10),
      child: Text(label, style: Theme.of(context).textTheme.titleMedium),
    );
    Widget option(
      String label, {
      required bool value,
      required ValueChanged<bool>? onChanged,
    }) => SwitchListTile.adaptive(
      contentPadding: EdgeInsets.zero,
      activeTrackColor: Theme.of(context).colorScheme.onSurfaceVariant,
      title: Text(label),
      value: value,
      onChanged: onChanged,
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
      children: [
        ?header,
        heading(l.glanceMode),
        const GlanceAppearance(),
        heading(l.glanceText),
        GlanceSegments<DesignTextSize>(
          values: {
            DesignTextSize.standard: l.glanceStandard,
            DesignTextSize.large: l.glanceLarge,
            DesignTextSize.larger: l.glanceLarger,
          },
          selected: design.size,
          onChanged: (v) => update(design.copyWith(size: v)),
        ),
        heading(l.glanceDefaultWindow),
        GlanceSegments<int>(
          values: {
            for (final h in DesignPreferences.windows)
              h: l.timeframeHoursShort(h),
          },
          selected: design.hours,
          onChanged: (v) => update(design.copyWith(hours: v)),
        ),
        const SizedBox(height: 20),
        option(
          l.glanceRangeBand,
          value: design.showRangeBand,
          onChanged: (v) => update(design.copyWith(showRangeBand: v)),
        ),
        option(
          l.glanceRangeColors,
          value: design.showRangeColors,
          onChanged: (v) => update(design.copyWith(showRangeColors: v)),
        ),
        option(
          l.glanceEvents,
          value: design.showEvents,
          onChanged: (v) => update(design.copyWith(showEvents: v)),
        ),
        option(
          l.glanceEventColors,
          value: design.eventColors,
          onChanged: design.showEvents
              ? (v) => update(design.copyWith(eventColors: v))
              : null,
        ),
        if (design.showEvents)
          Wrap(
            spacing: 20,
            runSpacing: 8,
            children: [
              for (final (icon, text, color) in [
                (
                  Icons.restaurant_rounded,
                  l.journalMeal,
                  GlanceColors.food(context),
                ),
                (
                  Icons.bedtime_outlined,
                  l.journalSleep,
                  GlanceColors.sleep(context),
                ),
                (
                  Icons.directions_run_rounded,
                  l.journalExercise,
                  GlanceColors.exercise(context),
                ),
              ])
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      icon,
                      size: 18,
                      color: design.eventColors ? color : null,
                    ),
                    const SizedBox(width: 5),
                    Text(text),
                  ],
                ),
            ],
          ),
        const SizedBox(height: 20),
        TextButton(
          onPressed: () => update(const DesignPreferences()),
          child: Text(l.glanceReset),
        ),
      ],
    );
  }
}
