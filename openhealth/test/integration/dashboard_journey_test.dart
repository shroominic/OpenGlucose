import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/main.dart';
import 'package:openglucose/src/app_controller.dart';
import 'package:openglucose/src/dashboard_chart.dart';
import 'package:openglucose/src/demo_driver.dart';
import 'package:openglucose/src/healthkit_export.dart';
import 'package:openglucose/src/journal/journal.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'a sample sleep interval follows the chart, stays local and can be deleted',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(393, 852));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({
        'openHealth.onboarding.completed': true,
      });
      final preferences = await SharedPreferences.getInstance();
      final controller = CgmAppController(
        preferences: preferences,
        driver: DemoCgmDriver(),
      );
      await controller.initialize();
      final export = HealthExportController(
        preferences: preferences,
        writesAllowed: false,
      )..initialize();
      await tester.pumpWidget(
        OpenGlucoseApp(
          controller: controller,
          healthExport: export,
          preferences: preferences,
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(Finder button) async {
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      // From an inactive tab, Connect must actually return to the scan controls.
      await tap(find.byKey(const ValueKey('glance-log')));
      await tap(find.byTooltip('Settings'));
      await tap(find.text('Connect a sensor'));
      expect(find.text('Find my sensor'), findsOneWidget);
      await tap(find.text('Explore sample data'));
      await tap(find.byTooltip('Settings'));
      await tap(find.text('Dark'));
      await tap(find.text('12h'));
      await tester.pageBack();
      await tester.pumpAndSettle();
      CgmDashboardChart chart() =>
          tester.widget<CgmDashboardChart>(find.byType(CgmDashboardChart));
      expect(chart().initialHours, 12);
      expect(
        Theme.of(tester.element(find.byType(CgmDashboardChart))).brightness,
        Brightness.dark,
      );
      final initialCount = chart().events.length;
      await tap(find.byKey(const ValueKey('glance-add')));
      await tap(find.text('Sleep'));
      expect(find.byKey(const ValueKey('journalStartTime')), findsOneWidget);
      expect(find.byKey(const ValueKey('journalEndTime')), findsOneWidget);
      await tap(find.text('Save'));
      expect(find.text('Sleep'), findsNWidgets(2));
      await tap(find.byKey(const ValueKey('glance-now')));
      expect(chart().events.length, initialCount + 1);
      final added = chart().events.singleWhere(
        (event) => journalEventEnd(event) == chart().now!.toUtc(),
      );
      final bar = find.byKey(ValueKey(('chart-period', added.id)));
      expect(tester.getSize(bar).width, greaterThan(100));
      // A shared hit area sits above the painted tracks. Touch the part
      // after the earlier sleep period and before the exercise period.
      final track = tester.getRect(bar);
      await tester.tapAt(track.centerLeft + Offset(track.width * .8, 0));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('journalEndTime')), findsOneWidget);
      await tap(find.text('Delete'));
      await tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      expect(chart().events.length, initialCount);
      expect(bar, findsNothing);
      expect(controller.snapshot, isNull);
      expect(controller.sensors, isEmpty);
      expect(
        preferences.getKeys().where((key) => key.contains('journal')),
        isEmpty,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      export.dispose();
    },
    tags: 'integration',
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}
