import 'dart:async';

import 'package:cgm_discovery/cgm_discovery.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/app_controller.dart';
import 'package:openglucose/src/beta_sensor_card.dart';
import 'package:openglucose/src/glance_theme.dart';
import 'package:openglucose/src/nearby_sensor_card.dart';

Widget _app({
  required Future<BetaCheckResult> Function(Future<bool> Function()) onCheck,
  BetaSensorFamily family = BetaSensorFamily.sibionics,
  Locale locale = const Locale('en'),
  bool busy = false,
  bool multipleNearby = false,
}) => MaterialApp(
  locale: locale,
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  theme: glanceTheme(Brightness.light),
  home: Scaffold(
    body: ListView(
      children: [
        BetaSensorCard(
          family: family,
          rssi: -45,
          busy: busy,
          multipleNearby: multipleNearby,
          onCheck: onCheck,
        ),
      ],
    ),
  ),
);

Future<void> _open(WidgetTester tester) async {
  final check = find.byType(OutlinedButton);
  await tester.ensureVisible(check);
  await tester.pumpAndSettle();
  await tester.tap(check);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'signal bars follow Bluetooth strength and expose a readable label',
    (tester) async {
      for (final sample in [
        (-94, 1, 'Weak'),
        (-85, 2, 'Fair'),
        (-70, 3, 'Good'),
        (-55, 4, 'Strong'),
        (0, 0, ''),
        (127, 0, ''),
        (-127, 0, ''),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: glanceTheme(Brightness.dark),
            home: Scaffold(body: BluetoothSignal(rssi: sample.$1)),
          ),
        );
        await tester.pumpAndSettle();
        final signal = find.byType(BluetoothSignal);
        final label = sample.$2 == 0
            ? 'Bluetooth signal unavailable'
            : '${sample.$3} Bluetooth signal';
        expect(find.byTooltip(label), findsOneWidget);
        expect(find.bySemanticsLabel(label), findsOneWidget);
        final ink = Theme.of(tester.element(signal)).colorScheme.onSurface;
        final bars = tester.widgetList<AnimatedContainer>(
          find.descendant(of: signal, matching: find.byType(AnimatedContainer)),
        );
        expect(
          bars.where((bar) => (bar.decoration! as BoxDecoration).color == ink),
          hasLength(sample.$2),
        );
      }
    },
  );

  testWidgets('Libre is discovery only and offers no connection action', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        family: BetaSensorFamily.libre,
        onCheck: (_) => throw StateError('Unexpected check'),
      ),
    );
    expect(find.text('Possible FreeStyle Libre sensor'), findsOneWidget);
    expect(find.text('Beta'), findsOneWidget);
    expect(find.byTooltip('Strong Bluetooth signal'), findsOneWidget);
    expect(find.textContaining('RSSI'), findsNothing);
    expect(find.textContaining('dBm'), findsNothing);
    expect(find.textContaining('Discovery only'), findsOneWidget);
    expect(find.byType(OutlinedButton), findsNothing);
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets('another nearby match prevents even a pending confirmation', (
    tester,
  ) async {
    final l10n = lookupAppLocalizations(const Locale('en'));
    var attempts = 0;
    Future<BetaCheckResult> check(Future<bool> Function() confirm) async {
      if (!await confirm()) return BetaCheckResult.cancelled;
      attempts++;
      return BetaCheckResult.matched;
    }

    await tester.pumpWidget(_app(onCheck: check, multipleNearby: true));
    expect(find.text(l10n.betaMultipleNearby), findsOneWidget);
    expect(find.text(l10n.betaCheckConnection), findsNothing);
    await tester.pumpWidget(_app(onCheck: check));
    await _open(tester);
    await tester.pumpWidget(_app(onCheck: check, multipleNearby: true));
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(attempts, 0);
    expect(find.text(l10n.betaMultipleNearby), findsOneWidget);
    expect(find.text(l10n.betaCheckConnection), findsNothing);
  });

  testWidgets('every attempt requires consent and Enter defaults to Cancel', (
    tester,
  ) async {
    var attempts = 0;
    await tester.pumpWidget(
      _app(
        onCheck: (confirm) async {
          if (!await confirm()) return BetaCheckResult.cancelled;
          attempts++;
          return BetaCheckResult.matched;
        },
      ),
    );
    expect(find.text('Possible SIBIONICS sensor'), findsOneWidget);
    expect(
      find.textContaining('No glucose readings or history'),
      findsOneWidget,
    );
    expect(find.text('Connect'), findsNothing);
    await _open(tester);
    expect(find.textContaining('may have bugs'), findsOneWidget);
    expect(find.textContaining('another receiver'), findsOneWidget);
    expect(
      find.textContaining('checks Bluetooth services, then disconnects'),
      findsOneWidget,
    );
    expect(find.textContaining('medical decisions'), findsOneWidget);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Cancel'))
          .autofocus,
      isTrue,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(attempts, 0);
    await _open(tester);
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(attempts, 1);
    expect(find.textContaining('does not confirm the model'), findsOneWidget);
    await _open(tester);
    await tester.tapAt(const Offset(2, 2));
    await tester.pumpAndSettle();
    expect(attempts, 1);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('both local and shared busy states block additional attempts', (
    tester,
  ) async {
    final result = Completer<BetaCheckResult>();
    var attempts = 0;
    Future<BetaCheckResult> check(Future<bool> Function() confirm) async {
      if (!await confirm()) return BetaCheckResult.cancelled;
      attempts++;
      return result.future;
    }

    final button = find.byType(OutlinedButton);
    await tester.pumpWidget(_app(onCheck: check, busy: true));
    expect(tester.widget<OutlinedButton>(button).onPressed, isNull);
    await tester.pumpWidget(_app(onCheck: check));
    await _open(tester);
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(tester.widget<OutlinedButton>(button).onPressed, isNull);
    expect(find.text('Checking connection…'), findsOneWidget);
    expect(attempts, 1);
    result.complete(BetaCheckResult.mismatch);
    await tester.pumpAndSettle();
    expect(find.textContaining('services did not match'), findsOneWidget);
    expect(tester.widget<OutlinedButton>(button).onPressed, isNotNull);
  });

  testWidgets('lost candidates and native errors use safe feedback', (
    tester,
  ) async {
    for (final result in [
      BetaCheckResult.unavailable,
      BetaCheckResult.failed,
      null,
    ]) {
      await tester.pumpWidget(
        _app(
          family: BetaSensorFamily.anytime,
          onCheck: (confirm) async {
            if (!await confirm()) return BetaCheckResult.cancelled;
            if (result == null) throw StateError('Private platform detail');
            return result;
          },
        ),
      );
      expect(find.text('Possible Yuwell Anytime sensor'), findsOneWidget);
      await _open(tester);
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          result == BetaCheckResult.unavailable
              ? 'no longer available'
              : 'check could not finish',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Private platform detail'), findsNothing);
    }
  });

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets(
      'localized warning remains usable at large text sizes (${locale.languageCode})',
      (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 560);
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final l10n = lookupAppLocalizations(locale);
        await tester.pumpWidget(
          _app(
            locale: locale,
            family: BetaSensorFamily.anytime,
            onCheck: (confirm) async {
              if (!await confirm()) return BetaCheckResult.cancelled;
              return BetaCheckResult.matched;
            },
          ),
        );
        await tester.pumpAndSettle();
        await _open(tester);
        expect(find.text(l10n.betaCheckWarning), findsOneWidget);
        expect(find.text(l10n.betaCheckScope), findsOneWidget);
        await tester.tap(find.text(l10n.cancel));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
