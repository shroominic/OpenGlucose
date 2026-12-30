import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/dashboard_chart.dart';
import 'package:openglucose/src/display_preferences.dart';
import 'package:openglucose/src/glance_dashboard.dart';
import 'package:openglucose/src/glance_theme.dart';
import 'package:openglucose/src/journal/journal.dart';

void main() {
  testWidgets(
    'inspect an earlier peak and add context only to this sample chart',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(393, 852));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final now = DateTime.utc(2025, 6, 12, 12);
      final readings = [
        for (var ago = 180; ago >= 0; ago -= 5)
          CgmReading(
            source: CgmRecordSource.vendor,
            recordedAt: now.subtract(Duration(minutes: ago)),
            valueMgdl: switch (ago) {
              60 => 148,
              20 => 136,
              _ => 105,
            },
          ),
      ];
      Future<void> openSample() async {
        await tester.pumpWidget(
          MaterialApp(
            theme: glanceTheme(Brightness.light),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            locale: const Locale('en'),
            home: Scaffold(
              body: GlanceDashboard(
                sample: true,
                clock: now,
                readings: readings,
                latest: readings.last,
                preferences: const DisplayPreferences(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      Future<void> tap(Finder button) async {
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      List<HealthEvent> events() => tester
          .widget<CgmDashboardChart>(find.byType(CgmDashboardChart))
          .events;
      bool coffee(HealthEvent event) =>
          JournalKind.of(event) == JournalKind.coffee;

      // An answered rise has no question mark. Its ring still opens it.
      Future<void> inspect() async {
        final ring = find.semantics.byLabel(RegExp('^Peak, 136 mg/dL · '));
        expect(ring, findsOne);
        final stamp = TimeOfDay.fromDateTime(
          now.subtract(const Duration(minutes: 20)).toLocal(),
        ).format(tester.element(find.byType(CgmDashboardChart)));
        expect(ring.evaluate().single.label, endsWith(stamp));
        tester.semantics.tap(ring);
        await tester.pumpAndSettle();
      }

      final more = find.byKey(const ValueKey('peak-add-more'));
      final close = find.byKey(const ValueKey('peak-close'));
      final add = find.byKey(const ValueKey('journal-kind-coffee'));
      await openSample();
      final initialCount = events().length;
      await inspect();
      expect(find.text('Peak 2 of 2'), findsOneWidget);
      await tap(find.byTooltip('Previous peak'));
      expect(find.text('Peak 1 of 2'), findsOneWidget);
      // The meal in the log answers this rise. Adding more is optional.
      expect(add, findsNothing);
      await tap(more);
      await tap(add);
      // Coffee needs no more input. It saves and returns to Now.
      expect(find.text('Event saved to Log.'), findsOneWidget);
      expect(close, findsNothing);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('Event saved to Log.'), findsNothing);

      expect(events(), hasLength(initialCount + 1));
      final added = events().singleWhere(coffee);
      expect(added.source, DataSource.manual);
      expect(added.timestamp, now.subtract(const Duration(minutes: 90)));
      expect(find.byIcon(Icons.coffee_outlined), findsOneWidget);

      await inspect();
      await tap(more);
      await tap(find.byKey(const ValueKey('journal-kind-meal')));
      await tap(find.byType(CloseButton).last);
      await tap(close);
      expect(events(), hasLength(initialCount + 1));
      expect(events().singleWhere(coffee).id, added.id);

      await tester.pumpWidget(const SizedBox.shrink());
      await openSample();
      expect(events(), hasLength(initialCount));
      expect(events().where(coffee), isEmpty);
    },
    tags: 'integration',
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}
