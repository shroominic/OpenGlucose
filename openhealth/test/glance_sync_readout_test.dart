import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/display_preferences.dart';
import 'package:openglucose/src/glance_readout.dart';
import 'package:openglucose/src/glance_theme.dart';
import 'package:openglucose/src/mock_scenarios.dart';

final _now = DateTime(2026, 2, 2, 10);
const _sync = CgmSessionSnapshot(
  stage: CgmSyncStage.ready,
  statusText: '',
  sensor: MockScenarioCatalog.sensor,
  capabilities: CgmCapabilities(supportsHistory: true),
  sessionInfo: CgmSessionInfo(elapsedMinutes: 80),
  historySync: CgmHistorySyncState(inProgress: true),
);
final _reading = CgmReading(
  valueMgdl: 108,
  recordedAt: _now,
  source: CgmRecordSource.vendor,
  sensorMinute: 80,
);

Widget _readout(
  CgmSessionSnapshot session, {
  CgmReading? latest,
  CgmReading? selected,
  Locale locale = const Locale('en'),
}) => MaterialApp(
  theme: glanceTheme(Brightness.dark),
  locale: locale,
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  home: Scaffold(
    body: Center(
      child: GlanceReadout(
        now: _now,
        latest: latest,
        snapshot: session,
        readings: session.history,
        preferences: const DisplayPreferences(),
        selected: selected,
        showRangeColors: true,
        onReturn: () {},
      ),
    ),
  ),
);

void main() {
  final progress = find.byType(CircularProgressIndicator);

  testWidgets('sync progress changes do not repeat the live announcement', (
    tester,
  ) async {
    for (final count in [1, 2]) {
      await tester.pumpWidget(
        _readout(
          _sync.copyWith(
            historySync: _sync.historySync.copyWith(
              storedCount: count,
              totalAvailable: 4,
            ),
          ),
        ),
      );
      final live = find.semantics.byPredicate(
        (node) => node.flagsCollection.isLiveRegion,
      );
      final announcement = live.evaluate().single;
      expect(announcement.label, contains('Syncing'));
      expect(announcement.label, contains('Waiting for the first reading'));
      expect(announcement.value, isEmpty);
      final bar = find.semantics.byLabel('History sync').evaluate().single;
      expect(bar.value, '${count * 25}');
      expect(bar.flagsCollection.isLiveRegion, isFalse);
    }
  });

  testWidgets(
    'first-day context follows the displayed point without adjusting it',
    (tester) async {
      final late = _reading.copyWith(sensorMinute: Duration.minutesPerDay);
      final hint = find.byKey(const ValueKey('sensorFirstDayHint'));
      await tester.pumpWidget(_readout(_sync, latest: _reading));
      expect(hint, findsOneWidget);
      expect(find.text('108'), findsOneWidget);
      await tester.pumpWidget(_readout(_sync, latest: late));
      expect(hint, findsNothing);
      await tester.pumpWidget(
        _readout(_sync, latest: late, selected: _reading),
      );
      expect(hint, findsOneWidget);
      await tester.pumpWidget(
        _readout(_sync.copyWith(stage: CgmSyncStage.error), latest: _reading),
      );
      expect(hint, findsNothing);
    },
  );

  testWidgets('only the unavailable status is announced as a live region', (
    tester,
  ) async {
    final session = _sync.copyWith(stage: CgmSyncStage.disconnected);
    final live = find.byWidgetPredicate(
      (w) => w is Semantics && w.properties.liveRegion == true,
    );
    await tester.pumpWidget(_readout(session, latest: _reading));
    expect(
      find.descendant(of: live, matching: find.text('Disconnected')),
      findsOneWidget,
    );
    expect(find.descendant(of: live, matching: find.text('108')), findsNothing);
    await tester.pumpWidget(_readout(session, selected: _reading));
    expect(
      find.descendant(of: live, matching: find.text('History')),
      findsNothing,
    );
    expect(find.text('108'), findsOneWidget);
  });

  testWidgets('a rejected sample is distinct from pairing or a first reading', (
    tester,
  ) async {
    final session = _sync.copyWith(
      health: const CgmHealthSnapshot(liveReadingRejected: true),
      history: [_reading.copyWith(isDisplayProvisional: true)],
    );
    for (final busy in [true, false]) {
      await tester.pumpWidget(
        _readout(
          session.copyWith(
            historySync: CgmHistorySyncState(inProgress: busy),
          ),
        ),
      );
      expect(find.text('Connected'), findsOneWidget);
      expect(find.textContaining('verify the latest reading'), findsOneWidget);
      expect(find.text('108'), findsNothing);
      expect(find.text('Syncing'), findsNothing);
      expect(find.text('Waiting for the first reading'), findsNothing);
    }
    await tester.pumpWidget(
      _readout(session.copyWith(stage: CgmSyncStage.disconnected)),
    );
    expect(find.text('Disconnected'), findsOneWidget);
    expect(find.textContaining('verify the latest reading'), findsNothing);
    await tester.pumpWidget(_readout(_sync, latest: _reading));
    expect(find.text('108'), findsOneWidget);
    expect(find.textContaining('verify the latest reading'), findsNothing);
  });

  testWidgets('a reported sensor fault is distinct from an unverified reply', (
    tester,
  ) async {
    final session = _sync.copyWith(
      health: const CgmHealthSnapshot(
        malfunction: true,
        liveReadingRejected: true,
      ),
      history: [_reading],
    );
    await tester.pumpWidget(_readout(session));
    expect(find.text('Sensor reports a fault'), findsOneWidget);
    expect(find.text('108'), findsNothing);
    expect(find.text('Syncing'), findsNothing);
    expect(find.textContaining('verify the latest reading'), findsNothing);
    await tester.pumpWidget(_readout(session, selected: _reading));
    expect(find.text('108'), findsOneWidget);
    expect(find.text('History'), findsOneWidget);
    await tester.pumpWidget(_readout(_sync, latest: _reading));
    expect(find.text('Sensor reports a fault'), findsNothing);
    expect(find.text('108'), findsOneWidget);
  });

  testWidgets('a background range check keeps the waiting state stable', (
    tester,
  ) async {
    final previous = _reading.copyWith(isDisplayProvisional: true);
    final session = _sync.copyWith(
      history: [previous],
      latestReading: previous,
      historySync: CgmHistorySyncState(
        inProgress: true,
        lastSyncAt: _now,
        startIndex: 81,
        targetIndex: 80,
      ),
    );
    await tester.pumpWidget(_readout(session));
    expect(find.text('Waiting for glucose update'), findsOneWidget);
    expect(find.text('Syncing'), findsNothing);
    expect(find.text('108'), findsNothing);
    expect(progress, findsNothing);
    await tester.pumpWidget(
      _readout(
        session.copyWith(
          historySync: session.historySync.copyWith(targetIndex: 81),
        ),
      ),
    );
    expect(find.text('Syncing'), findsOneWidget);
    expect(progress, findsOneWidget);
  });

  testWidgets('waiting and syncing have one status and no placeholder value', (
    tester,
  ) async {
    await tester.pumpWidget(_readout(_sync));
    expect(find.text('Syncing'), findsOneWidget);
    expect(find.text('Waiting for the first reading'), findsOneWidget);
    expect(find.byKey(const ValueKey('glanceReading')), findsNothing);
    expect(find.text('Warmup complete'), findsNothing);
    expect(find.text('Waiting'), findsNothing);
    expect(progress, findsOneWidget);
    expect(tester.widget<CircularProgressIndicator>(progress).value, isNull);

    await tester.pumpWidget(
      _readout(_sync.copyWith(historySync: const CgmHistorySyncState())),
    );
    expect(progress, findsNothing);
    expect(find.text('Syncing'), findsNothing);
    expect(find.text('Waiting for the first reading'), findsOneWidget);
    expect(find.byKey(const ValueKey('glanceReading')), findsNothing);
  });

  testWidgets('a resumed transfer does not promote a recent cache', (
    tester,
  ) async {
    final session = _sync.copyWith(
      stage: CgmSyncStage.syncing,
      latestReading: _reading,
      history: [_reading],
      historySync: _sync.historySync.copyWith(
        storedCount: 8,
        totalAvailable: 8,
      ),
    );
    await tester.pumpWidget(_readout(session));
    expect(find.text('108'), findsNothing);
    expect(find.text('Syncing'), findsOneWidget);
    expect(find.text('Reconnecting'), findsNothing);
    expect(find.text('Waiting for glucose update'), findsOneWidget);
    expect(find.text('Latest reading at 10:00'), findsOneWidget);
    expect(tester.widget<CircularProgressIndicator>(progress).value, isNull);

    // A late update from a previous connection cannot override the stage.
    await tester.pumpWidget(_readout(session, latest: _reading));
    expect(find.text('108'), findsNothing);
    expect(find.text('Reconnecting'), findsOneWidget);
    expect(find.text('Syncing'), findsNothing);
  });

  testWidgets('measured progress fits a narrow Chinese layout', (tester) async {
    await tester.binding.setSurfaceSize(const Size(240, 540));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      _readout(
        _sync.copyWith(
          stage: CgmSyncStage.syncing,
          historySync: _sync.historySync.copyWith(
            storedCount: 10,
            totalAvailable: 40,
          ),
        ),
        locale: const Locale('zh'),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(tester.widget<CircularProgressIndicator>(progress).value, .25);
    expect(find.text('同步中'), findsOneWidget);
    expect(find.text('正在等待首次读数'), findsOneWidget);
  });

  testWidgets('warmup, faults and disconnects supersede a busy history flag', (
    tester,
  ) async {
    for (final (session, label) in [
      (
        _sync.copyWith(sessionInfo: const CgmSessionInfo(elapsedMinutes: 35)),
        'Warming up',
      ),
      (_sync.copyWith(stage: CgmSyncStage.disconnected), 'Disconnected'),
      (_sync.copyWith(stage: CgmSyncStage.error), 'Error'),
      (_sync.copyWith(stage: CgmSyncStage.connecting), 'Connecting'),
      (
        _sync.copyWith(health: const CgmHealthSnapshot(expired: true)),
        'Sensor expired',
      ),
      (
        _sync.copyWith(health: const CgmHealthSnapshot(signalLost: true)),
        'Glucose unavailable',
      ),
    ]) {
      await tester.pumpWidget(_readout(session));
      expect(find.text(label), findsOneWidget);
      expect(progress, findsNothing);
      expect(find.text('Syncing'), findsNothing);
      expect(find.text('Waiting for the first reading'), findsNothing);
    }
  });

  testWidgets('a cached value stays historical while sync catches up', (
    tester,
  ) async {
    final stale = _reading.copyWith(
      recordedAt: _now.subtract(const Duration(minutes: 11)),
    );
    final session = _sync.copyWith(latestReading: stale, history: [stale]);
    for (final stage in [CgmSyncStage.ready, CgmSyncStage.syncing]) {
      await tester.pumpWidget(_readout(session.copyWith(stage: stage)));
      expect(find.text('108'), findsNothing);
      expect(find.text('Stale'), findsOneWidget);
      expect(find.text('Latest reading at 09:49'), findsOneWidget);
      expect(find.text('Syncing'), findsOneWidget);
      expect(find.text('Reconnecting'), findsNothing);
    }

    await tester.pumpWidget(_readout(session, selected: stale));
    expect(find.text('108'), findsOneWidget);
    expect(find.text('History'), findsOneWidget);
    expect(find.text('Back to latest'), findsOneWidget);
    expect(progress, findsNothing);

    await tester.pumpWidget(_readout(session, latest: _reading));
    expect(find.text('108'), findsOneWidget);
    expect(find.text('In range'), findsOneWidget);
    expect(find.text('Syncing'), findsOneWidget);
    expect(progress, findsNothing);
  });
}
