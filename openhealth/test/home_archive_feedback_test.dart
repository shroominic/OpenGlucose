import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/main.dart';
import 'package:openglucose/src/app_controller.dart';
import 'package:openglucose/src/demo_driver.dart';
import 'package:openglucose/src/health_state_store.dart';
import 'package:openglucose/src/healthkit_export.dart';
import 'package:openglucose/src/ios_export_share.dart';
import 'package:openglucose/src/journal/journal.dart';
import 'package:openglucose/src/sensor_archive.dart';
import 'package:openglucose/src/sensor_lifecycle_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'home keeps only compact expiry while Current sensor owns lifecycle card',
    (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'openHealth.onboarding.completed': true,
      });
      final preferences = await SharedPreferences.getInstance();
      final controller = CgmAppController(
        preferences: preferences,
        driver: DemoCgmDriver(),
      );
      await controller.initialize();

      await tester.pumpWidget(
        OpenGlucoseApp(
          controller: controller,
          healthExport: HealthExportController(
            preferences: preferences,
            writesAllowed: false,
          )..initialize(),
          preferences: preferences,
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Find my sensor'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Connect'));
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(SensorLifecycleCard), findsNothing);
      expect(_compactExpiryText(), findsOneWidget);

      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('exportCurrentSensorShortcut')),
        findsNothing,
      );
      await tester.tap(find.text('Current sensor'));
      await tester.pumpAndSettle();

      expect(find.byType(SensorLifecycleCard), findsOneWidget);
      expect(find.text('Sensor lifecycle'), findsOneWidget);
      expect(find.text('Export raw readings'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    },
  );

  testWidgets('archive preview offers one-tap sharing', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'openHealth.onboarding.completed': true,
    });
    final preferences = await SharedPreferences.getInstance();
    final fixture = _archivedHistoryFixture(includePostWarmup: false);
    final store = _MemoryHealthStateStore(fixture.values);
    final controller = CgmAppController(
      preferences: preferences,
      driver: _NoSensorDriver(),
      healthStateStore: store,
    );
    await controller.initialize();

    await tester.pumpWidget(
      OpenGlucoseApp(
        controller: controller,
        healthExport: HealthExportController(
          preferences: preferences,
          healthStateStore: store,
          writesAllowed: false,
        )..initialize(),
        preferences: preferences,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('exportCurrentSensorShortcut')),
      findsNothing,
    );
    await tester.tap(find.text('Sensor archive'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(fixture.session.serial));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();

    final exportLabel = find.text('Export data');
    expect(exportLabel, findsOneWidget);
    final exportButton = find.ancestor(
      of: exportLabel,
      matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
    );
    expect(exportButton, findsOneWidget);
    expect(tester.widget<ButtonStyleButton>(exportButton).onPressed, isNotNull);

    await tester.tap(exportLabel);
    await tester.pumpAndSettle();

    expect(find.text('Archived readings'), findsOneWidget);
    expect(find.text('1 glucose reading'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('archivedExportWarmupDisclosure')),
      findsOneWidget,
    );
    expect(find.text('1 from warmup'), findsOneWidget);
    expect(find.text('No sensor or device IDs'), findsOneWidget);
    expect(find.byKey(const ValueKey('includeCsvActivities')), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('archivedSensorExportFormatPicker')),
      findsNothing,
    );
    for (final format in const <({String key, String shareLabel})>[
      (key: 'confirmArchivedSensorExport', shareLabel: 'Share CSV'),
      (key: 'exportFormatTxt', shareLabel: 'Share TXT'),
      (key: 'exportFormatXlsx', shareLabel: 'Share Excel'),
    ]) {
      expect(find.byKey(ValueKey(format.key)).hitTestable(), findsOneWidget);
      expect(find.text(format.shareLabel).hitTestable(), findsOneWidget);
    }
    final fields = [
      'Glucose values in mg/dL and mmol/L',
      'Reading times, source, and sensor minute',
      'Raw quality fields and provisional state',
      'Archive reason and session timing',
    ].map(find.textContaining);
    for (final field in fields) {
      expect(field, findsNothing);
    }
    await tester.tap(find.text('File details'));
    await tester.pumpAndSettle();
    for (final field in fields) {
      expect(field, findsOneWidget);
    }
    expect(find.textContaining('Session start and last reading'), findsNothing);
    await tester.tap(find.text('File details'));
    await tester.pumpAndSettle();
    for (final field in fields) {
      expect(field, findsNothing);
    }
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.text('Archived readings'), findsNothing);
    expect(exportButton.hitTestable(), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets(
    'large iOS archive invokes the native share bridge once while guarded',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final temporaryDirectory = Directory.systemTemp.createTempSync(
        'openglucose-large-export-widget-test-',
      );
      addTearDown(() {
        if (temporaryDirectory.existsSync()) {
          temporaryDirectory.deleteSync(recursive: true);
        }
      });
      const pathProviderChannel = MethodChannel(
        'plugins.flutter.io/path_provider',
      );
      const shareChannel = MethodChannel(IosExportShare.channelName);
      final shareCompletion = Completer<String>();
      MethodCall? shareCall;
      var shareInvocationCount = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathProviderChannel, (call) async {
            expect(call.method, 'getTemporaryDirectory');
            return temporaryDirectory.path;
          });
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(shareChannel, (call) {
            shareInvocationCount += 1;
            shareCall = call;
            return shareCompletion.future;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(pathProviderChannel, null);
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(shareChannel, null);
      });

      SharedPreferences.setMockInitialValues(<String, Object>{
        'openHealth.onboarding.completed': true,
      });
      final preferences = await SharedPreferences.getInstance();
      final fixture = _archivedHistoryFixture(readingCount: 5000);
      final store = _MemoryHealthStateStore(fixture.values);
      final controller = CgmAppController(
        preferences: preferences,
        driver: _NoSensorDriver(),
        healthStateStore: store,
      );
      await controller.initialize();

      await tester.pumpWidget(
        OpenGlucoseApp(
          controller: controller,
          healthExport: HealthExportController(
            preferences: preferences,
            healthStateStore: store,
            writesAllowed: false,
          )..initialize(),
          preferences: preferences,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sensor archive'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(fixture.session.serial));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pumpAndSettle();

      await _confirmArchiveExport(tester);

      expect(find.text('Preparing export…'), findsOneWidget);
      await _pumpUntil(
        tester,
        () => shareInvocationCount == 1,
        reason: 'the prepared export should reach the native iOS bridge',
      );

      expect(shareInvocationCount, 1);
      expect(shareCall?.method, 'shareFile');
      expect(find.text('Sharing export…'), findsOneWidget);
      final exportButton = find.byKey(
        const ValueKey<String>('exportArchivedSensorData'),
      );
      expect(tester.widget<OutlinedButton>(exportButton).onPressed, isNull);
      await tester.tap(exportButton);
      await tester.pump();
      expect(shareInvocationCount, 1);

      final shareArguments = Map<String, Object?>.from(
        shareCall?.arguments as Map<Object?, Object?>,
      );
      expect(shareArguments['subject'], 'Archived readings');
      final filePath = shareArguments['filePath']! as String;
      final file = File(filePath);
      expect(file.path, endsWith('openglucose-glucose-data.csv'));
      expect(file.existsSync(), isTrue);
      final contents = file.readAsStringSync();
      expect(contents.split('\r\n'), hasLength(5002));

      shareCompletion.complete('dismissed');
      await _pumpUntil(
        tester,
        () => find.text('Export data').evaluate().isNotEmpty,
        reason: 'the export guard should clear after the share sheet closes',
      );

      expect(find.text('Export data'), findsOneWidget);
      expect(file.existsSync(), isFalse);
      expect(shareInvocationCount, 1);

      debugDefaultTargetPlatformOverride = null;
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  testWidgets(
    'failed iOS share clears guarded state and a retry invokes native again',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final temporaryDirectory = Directory.systemTemp.createTempSync(
        'openglucose-retry-export-widget-test-',
      );
      addTearDown(() {
        if (temporaryDirectory.existsSync()) {
          temporaryDirectory.deleteSync(recursive: true);
        }
      });
      const pathProviderChannel = MethodChannel(
        'plugins.flutter.io/path_provider',
      );
      const shareChannel = MethodChannel(IosExportShare.channelName);
      final sharedFilePaths = <String>[];
      late String firstCsv;
      late List<String> retryLines;
      var shareInvocationCount = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathProviderChannel, (call) async {
            expect(call.method, 'getTemporaryDirectory');
            return temporaryDirectory.path;
          });
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(shareChannel, (call) async {
            shareInvocationCount += 1;
            final arguments = Map<String, Object?>.from(
              call.arguments as Map<Object?, Object?>,
            );
            sharedFilePaths.add(arguments['filePath']! as String);
            if (shareInvocationCount == 1) {
              firstCsv = File(sharedFilePaths.single).readAsStringSync();
              throw PlatformException(
                code: 'export_share_presentation_refused',
                message: 'Private path: ${sharedFilePaths.single}',
              );
            }
            retryLines = File(sharedFilePaths.last).readAsLinesSync();
            return 'dismissed';
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(pathProviderChannel, null);
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(shareChannel, null);
      });

      SharedPreferences.setMockInitialValues(<String, Object>{
        'openHealth.onboarding.completed': true,
      });
      final preferences = await SharedPreferences.getInstance();
      final fixture = _archivedHistoryFixture();
      final store = _MemoryHealthStateStore(fixture.values);
      final repository = InMemoryHealthRepository();
      final note = JournalKind.note.create(
        start: fixture.session.lastReadingAt!.subtract(
          const Duration(seconds: 30),
        ),
        text: 'Synthetic private text',
      );
      await repository.upsertEvents([note]);
      final journal = JournalController(open: () async => repository);
      addTearDown(journal.dispose);
      await journal.load();
      final controller = CgmAppController(
        preferences: preferences,
        driver: _NoSensorDriver(),
        healthStateStore: store,
      );
      await controller.initialize();

      await tester.pumpWidget(
        OpenGlucoseApp(
          controller: controller,
          journal: journal,
          healthExport: HealthExportController(
            preferences: preferences,
            healthStateStore: store,
            writesAllowed: false,
          )..initialize(),
          preferences: preferences,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sensor archive'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(fixture.session.serial));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Export data'));
      await tester.pumpAndSettle();
      final activities = find.byKey(const ValueKey('includeCsvActivities'));
      expect(tester.widget<CheckboxListTile>(activities).value, isFalse);
      await tester.tap(activities);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share CSV'));
      await tester.pump();
      await _pumpUntil(
        tester,
        () =>
            shareInvocationCount == 1 &&
            find.text('Try again').evaluate().isNotEmpty,
        reason: 'a native failure should clear the export guard',
      );

      const supportCode =
          'OGEXP1 phase=P03 op=export kind=platform '
          'code=export_share_presentation_refused';
      expect(find.text('Export failed.'), findsOneWidget);
      expect(find.textContaining('OGEXP1'), findsNothing);
      expect(find.textContaining('Private path'), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      expect(sharedFilePaths, hasLength(1));
      expect(File(sharedFilePaths.first).existsSync(), isFalse);
      expect(firstCsv, contains('activity_type'));
      expect(firstCsv, contains(',note,'));
      expect(firstCsv, isNot(contains('Synthetic private text')));
      expect(firstCsv, isNot(contains(note.id)));

      String? copied;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(SystemChannels.platform, null);
      });
      final copy = find.byTooltip('Copy support code');
      await tester.ensureVisible(copy);
      await tester.pumpAndSettle();
      await tester.tap(copy);
      await tester.pumpAndSettle();
      expect(copied, supportCode);
      expect(find.byTooltip('Support code copied'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(shareInvocationCount, 1);
      expect(tester.widget<CheckboxListTile>(activities).value, isFalse);
      await tester.tap(activities);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('exportFormatTxt')));
      await tester.pump();
      await _pumpUntil(
        tester,
        () => shareInvocationCount == 2,
        reason: 'a retry should reach the native iOS bridge again',
      );
      await _pumpUntil(
        tester,
        () => find.text('Export data').evaluate().isNotEmpty,
        reason: 'the successful retry should clear the export guard',
      );

      expect(shareInvocationCount, 2);
      expect(find.text('Export failed.'), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      expect(sharedFilePaths, hasLength(2));
      expect(sharedFilePaths.last, endsWith('openglucose-glucose-data.txt'));
      expect(retryLines, hasLength(3));
      expect(retryLines.join(), isNot(contains('activity_type')));
      expect(
        retryLines.first,
        startsWith('archive_reason\tsession_started_at_utc\t'),
      );
      for (final id in [
        fixture.session.serial,
        fixture.session.deviceId,
        fixture.session.storageKey,
        fixture.session.displayName,
      ]) {
        expect(retryLines.join(), isNot(contains(id)));
      }
      expect(File(sharedFilePaths.last).existsSync(), isFalse);

      debugDefaultTargetPlatformOverride = null;
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    },
  );

  testWidgets(
    'sample data is offered after first-run onboarding with no history',
    (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final preferences = await SharedPreferences.getInstance();
      final store = _MemoryHealthStateStore(const <String, String>{});
      final controller = CgmAppController(
        preferences: preferences,
        driver: _NoSensorDriver(),
        healthStateStore: store,
      );
      await controller.initialize();

      await tester.pumpWidget(
        OpenGlucoseApp(
          controller: controller,
          healthExport: HealthExportController(
            preferences: preferences,
            healthStateStore: store,
            writesAllowed: false,
          )..initialize(),
          preferences: preferences,
        ),
      );
      await tester.pump();
      await tester.tap(
        find.byKey(const ValueKey<String>('onboardingSkipButton')),
      );
      await tester.pumpAndSettle();

      expect(controller.archivedSensors, isEmpty);
      expect(controller.allHistoricalReadings, isEmpty);
      expect(find.text('Explore sample data'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    },
  );

  testWidgets('sample data is hidden when archived glucose is retained', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'openHealth.onboarding.completed': true,
    });
    final preferences = await SharedPreferences.getInstance();
    final fixture = _archivedHistoryFixture();
    final store = _MemoryHealthStateStore(fixture.values);
    final controller = CgmAppController(
      preferences: preferences,
      driver: _NoSensorDriver(),
      healthStateStore: store,
    );
    await controller.initialize();

    await tester.pumpWidget(
      OpenGlucoseApp(
        controller: controller,
        healthExport: HealthExportController(
          preferences: preferences,
          healthStateStore: store,
          writesAllowed: false,
        )..initialize(),
        preferences: preferences,
      ),
    );
    await tester.pumpAndSettle();

    expect(controller.archivedSensors, hasLength(1));
    expect(controller.allHistoricalReadings, isNotEmpty);
    expect(find.text('Explore sample data'), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('historicalOverviewCard')),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });
}

Finder _compactExpiryText() => find.byWidgetPredicate((widget) {
  if (widget is! Text) {
    return false;
  }
  final value = widget.data ?? widget.textSpan?.toPlainText() ?? '';
  return RegExp(
    r'\b(?:\d+\s+days?\s+left|expires?)\b',
    caseSensitive: false,
  ).hasMatch(value);
});

Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  required String reason,
}) async {
  final deadline = DateTime.now().add(const Duration(seconds: 30));
  while (!condition() && DateTime.now().isBefore(deadline)) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 10));
  }
  expect(condition(), isTrue, reason: reason);
}

Future<void> _confirmArchiveExport(
  WidgetTester tester, {
  String action = 'confirmArchivedSensorExport',
}) async {
  await tester.pumpAndSettle();
  final export = find.byKey(const ValueKey<String>('exportArchivedSensorData'));
  await tester.ensureVisible(export);
  await tester.pumpAndSettle();
  expect(export.hitTestable(), findsOneWidget);
  await tester.tap(export);
  await tester.pumpAndSettle();
  final confirm = find.byKey(ValueKey(action));
  expect(confirm.hitTestable(), findsOneWidget);
  await tester.tap(confirm);
  await tester.pump();
}

({ArchivedSensorSession session, Map<String, String> values})
_archivedHistoryFixture({bool includePostWarmup = true, int? readingCount}) {
  final startedAt = DateTime(2026, 7, 1, 8);
  final endedAt = startedAt.add(const Duration(days: 15));
  const historyKey = 'openHealth.history.archive.feedback-session';
  final readings = readingCount == null
      ? <CgmReading>[
          CgmReading(
            valueMgdl: 171,
            source: CgmRecordSource.vendor,
            sensorMinute: 59,
            recordedAt: startedAt.add(const Duration(minutes: 59)),
          ),
          if (includePostWarmup)
            CgmReading(
              valueMgdl: 112,
              source: CgmRecordSource.vendor,
              sensorMinute: 60,
              recordedAt: startedAt.add(const Duration(hours: 1)),
            ),
        ]
      : List<CgmReading>.generate(
          readingCount,
          (index) => CgmReading(
            valueMgdl: 80 + (index % 60).toDouble(),
            source: CgmRecordSource.vendor,
            sensorMinute: index % 60,
            recordedAt: startedAt.add(Duration(seconds: index)),
          ),
          growable: false,
        );
  final session = ArchivedSensorSession(
    id: 'feedback-session',
    historyKey: historyKey,
    storageKey: 'aidex:feedback-archive',
    driverId: 'aidex-test',
    deviceId: 'feedback-device',
    displayName: 'Previous AiDEX',
    serial: 'ARCHIVE-CSV-001',
    model: 'AiDEX',
    reason: SensorArchiveReason.expired,
    readingCount: readings.length,
    startedAt: startedAt,
    endedAt: endedAt,
    lastReadingAt: readings.last.recordedAt,
  );
  return (
    session: session,
    values: <String, String>{
      'openHealth.sensorArchive': jsonEncode(<Object?>[session.toJson()]),
      historyKey: jsonEncode(
        readings.map((reading) => reading.toJson()).toList(growable: false),
      ),
    },
  );
}

class _NoSensorDriver implements CgmDriver {
  @override
  String get driverId => 'aidex-test';

  @override
  Stream<DiscoveredSensor> scan({
    Duration? timeout,
    bool allowDuplicates = true,
  }) async* {}

  @override
  Future<CgmSession> connect(DiscoveredSensor sensor) {
    throw StateError('No connection is expected in this fixture.');
  }
}

class _MemoryHealthStateStore implements HealthStateStore {
  _MemoryHealthStateStore(Map<String, String> values)
    : _values = Map<String, String>.of(values);

  final Map<String, String> _values;

  @override
  Future<void> initialize() async {}

  @override
  String? getString(String key) => _values[key];

  @override
  Future<void> remove(String key) async {
    _values.remove(key);
  }

  @override
  Future<void> setString(String key, String value) async {
    _values[key] = value;
  }
}
