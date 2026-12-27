import 'dart:convert';
import 'dart:io';

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/material.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/l10n/generated/app_localizations_en.dart';
import 'package:openglucose/src/display_preferences.dart';
import 'package:openglucose/src/glance_dashboard.dart';
import 'package:openglucose/src/glance_display_settings.dart';
import 'package:openglucose/src/glance_theme.dart';
import 'package:openglucose/src/live_activity_payload.dart';

import 'export_replay.dart';

// Keep historical data clearly labeled even in the recap and journal. These
// English-only overrides belong exclusively to the developer entrypoint.
class _ReplayLabels extends AppLocalizationsEn {
  @override
  String get sampleDataNotSensor => 'Local CSV replay · Times shifted';
  @override
  String get justNow => 'End of replay';
  @override
  String minutesAgo(int count) => '$count min before replay end';
  @override
  String get journalSample => 'Local replay · Changes are temporary';
  @override
  String get sampleWeeklyRecap => 'Replay weekly recap';
  @override
  String get openSampleWeeklyRecap => 'Open replay weekly recap';
  @override
  String get sampleDisplayNote => 'Changes apply only to this replay.';
}

class _ReplayDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _ReplayDelegate();
  @override
  bool isSupported(Locale locale) => locale.languageCode == 'en';
  @override
  Future<AppLocalizations> load(Locale locale) =>
      SynchronousFuture(_ReplayLabels());
  @override
  bool shouldReload(_ReplayDelegate old) => false;
}

/// Developer target only. Standard input crosses the desktop sandbox without
/// granting file access, embedding exports or passing paths to the app.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final end = DateTime.now();
  var sessions = const <List<CgmReading>>[];
  try {
    if (Platform.environment['OPENGLUCOSE_REPLAY_STDIN'] == '1') {
      final input = await stdin.transform(utf8.decoder).join();
      sessions = [
        for (final csv in input.split('\x00'))
          if (csv.isNotEmpty) parseExportCsv(csv, end: end),
      ];
    }
  } catch (_) {
    // Never print input or parsing exceptions in a replay.
  }
  runApp(ReplayDashboard(sessions: sessions, end: end));
}

/// Widget tests can supply the same private sessions as the interactive demo.
class ReplayDashboard extends StatelessWidget {
  const ReplayDashboard({required this.sessions, required this.end, super.key});

  final List<List<CgmReading>> sessions;
  final DateTime end;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    localizationsDelegates: const [
      _ReplayDelegate(),
      ...AppLocalizations.localizationsDelegates,
    ],
    theme: glanceTheme(Brightness.light),
    darkTheme: glanceTheme(Brightness.dark),
    home: Scaffold(
      appBar: AppBar(title: const Text('Private replay')),
      body: Builder(
        builder: (context) => ListView(
          children: [
            const ListTile(
              title: Text('Times are shifted. The journal resets on exit.'),
            ),
            if (sessions.isEmpty)
              const ListTile(title: Text('No readable exports.')),
            for (final (index, readings) in sessions.indexed)
              ListTile(
                key: ValueKey('replaySession$index'),
                title: Text('Session ${index + 1}'),
                enabled: readings.isNotEmpty,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => _ReplaySession(readings, end),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class _ReplaySession extends StatefulWidget {
  const _ReplaySession(this.readings, this.end);
  final List<CgmReading> readings;
  final DateTime end;

  @override
  State<_ReplaySession> createState() => _ReplaySessionState();
}

class _ReplaySessionState extends State<_ReplaySession> {
  DisplayPreferences _preferences = const DisplayPreferences();

  Future<void> _edit() => showGlanceDisplaySettings(
    context,
    initial: _preferences,
    sample: true,
    onSave: (next) async {
      if (!mounted) return false;
      setState(() => _preferences = next);
      return true;
    },
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: GlanceDashboard(
        sample: true,
        sampleEvents: const [],
        preferences: _preferences,
        readings: widget.readings,
        latest: widget.readings.reversed.where(isConfirmedGlucose).firstOrNull,
        clock: widget.end,
        onEditRange: _edit,
        onSettings: () async {
          await _edit();
          return false;
        },
      ),
    ),
  );
}
