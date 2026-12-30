import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/main.dart';
import 'package:openglucose/src/app_controller.dart';
import 'package:openglucose/src/health_state_store.dart';
import 'package:openglucose/src/healthkit_export.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'Mac first-run sample returns to welcome and continue persists only completion',
    (tester) async {
      const displayKey = 'openHealth.displayPreferences';
      const completedKey = 'openHealth.onboarding.completed';
      const savedDisplay = '{"targetLowMgdl":82,"targetHighMgdl":158}';
      SharedPreferences.setMockInitialValues({displayKey: savedDisplay});
      final preferences = await SharedPreferences.getInstance();
      final healthStore = _RecordingHealthStateStore();
      final driver = _NoSensorDriver();
      final controller = CgmAppController(
        preferences: preferences,
        driver: driver,
        healthStateStore: healthStore,
      );
      await controller.initialize();
      final app = OpenGlucoseApp(
        controller: controller,
        healthExport: HealthExportController(
          preferences: preferences,
          healthStateStore: healthStore,
          writesAllowed: false,
        )..initialize(),
        preferences: preferences,
      );
      final restrictedBefore = healthStore.snapshot;
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      expect(find.text('OpenGlucose for Mac'), findsOneWidget);
      expect(
        find.textContaining('depends on the Mac and sensor firmware'),
        findsOneWidget,
      );
      expect(find.textContaining('consult a doctor'), findsOneWidget);
      expect(
        find.textContaining('dosing, treatment or emergencies'),
        findsOneWidget,
      );
      expect(find.text('Find my sensor'), findsNothing);

      await tester.tap(find.text('Explore sample data'));
      await tester.pumpAndSettle();
      expect(find.text('Sample data — not from a sensor'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('glance-trends')));
      await tester.pumpAndSettle();
      expect(find.text('82–158 mg/dL'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('editReferenceRange')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Use default'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Save settings'));
      await tester.tap(find.text('Save settings'));
      await tester.pumpAndSettle();
      expect(find.text('70–120 mg/dL'), findsOneWidget);
      expect(preferences.getString(displayKey), savedDisplay);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('OpenGlucose for Mac'), findsOneWidget);
      expect(preferences.getBool(completedKey), isNull);

      await tester.ensureVisible(find.text('Continue to OpenGlucose'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue to OpenGlucose'));
      await tester.pumpAndSettle();
      expect(find.byType(CgmHomePage), findsOneWidget);
      expect(preferences.getBool(completedKey), isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      expect(find.byType(CgmHomePage), findsOneWidget);
      expect(find.text('OpenGlucose for Mac'), findsNothing);
      expect(preferences.getString(displayKey), savedDisplay);
      expect(controller.displayPreferences.targetLowMgdl, 82);
      expect(controller.displayPreferences.targetHighMgdl, 158);
      expect(healthStore.snapshot, restrictedBefore);
      expect(driver.scanCount, 0);
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'sample dashboard is explicit and leaves production state untouched',
    (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'openHealth.onboarding.completed': true,
        'unrelated.preference': 'keep-me',
      });
      final preferences = await SharedPreferences.getInstance();
      final healthStateStore = _RecordingHealthStateStore();
      final controller = CgmAppController(
        preferences: preferences,
        driver: _NoSensorDriver(),
        healthStateStore: healthStateStore,
      );
      await controller.initialize();
      final preferencesBefore = <String, Object?>{
        for (final key in preferences.getKeys()) key: preferences.get(key),
      };
      final restrictedStateBefore = healthStateStore.snapshot;

      await tester.pumpWidget(
        OpenGlucoseApp(
          controller: controller,
          healthExport: HealthExportController(
            preferences: preferences,
            healthStateStore: healthStateStore,
            writesAllowed: false,
          )..initialize(),
          preferences: preferences,
        ),
      );
      await tester.pump();

      expect(controller.snapshot, isNull);
      expect(find.text('Explore sample data'), findsOneWidget);
      await tester.tap(find.text('Explore sample data'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('sampleDashboard')),
        findsOneWidget,
      );
      expect(find.text('Sample data — not from a sensor'), findsOneWidget);
      expect(find.textContaining('Connected'), findsNothing);
      expect(controller.snapshot, isNull);
      expect(controller.sensors, isEmpty);
      expect(controller.archivedSensors, isEmpty);
      expect(<String, Object?>{
        for (final key in preferences.getKeys()) key: preferences.get(key),
      }, preferencesBefore);
      expect(healthStateStore.snapshot, restrictedStateBefore);

      await tester.tap(find.text('Trends'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Details'));
      await tester.tap(find.text('Details'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Open sample weekly recap'));
      await tester.tap(find.text('Open sample weekly recap'));
      await tester.pumpAndSettle();

      expect(find.text('Sample weekly recap'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('sampleWeeklyRecapBanner')),
        findsOneWidget,
      );
      expect(find.text('Sample data — not from a sensor'), findsOneWidget);
      expect(controller.snapshot, isNull);
      expect(healthStateStore.snapshot, restrictedStateBefore);

      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    },
  );
}

class _NoSensorDriver implements CgmDriver {
  int scanCount = 0;

  @override
  String get driverId => 'production-test';

  @override
  Stream<DiscoveredSensor> scan({
    Duration? timeout,
    bool allowDuplicates = true,
  }) async* {
    scanCount++;
  }

  @override
  Future<CgmSession> connect(DiscoveredSensor sensor) {
    throw StateError('The sample dashboard must never connect to a sensor.');
  }
}

class _RecordingHealthStateStore implements HealthStateStore {
  final Map<String, String> _values = <String, String>{};

  Map<String, String> get snapshot => Map<String, String>.of(_values);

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
