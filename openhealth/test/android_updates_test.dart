import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/android_updates.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _channel = MethodChannel('openglucose/github_updates');
const _lastCheck = 'openGlucose.apk.lastCheck';
const Map<String, Object> _offer = {
  'version': '1.2.3',
  'size': 12500000,
  'permission': true,
};

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;
  late SharedPreferences prefs;
  late List<MethodCall> calls;
  late FutureOr<Object?> Function() check;
  late FutureOr<String> Function() install;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    calls = [];
    check = () => _offer;
    install = () => 'installed';
    messenger.setMockMethodCallHandler(_channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'available' => true,
        'check' => check(),
        'install' => install(),
        'cancel' => null,
        _ => throw MissingPluginException(),
      };
    });
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });

  tearDown(() => messenger.setMockMethodCallHandler(_channel, null));

  int count(String method) => calls.where((c) => c.method == method).length;

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: AndroidUpdatePrompt(
          preferences: prefs,
          child: const Scaffold(body: AndroidUpdateRow()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  Future<void> resume(WidgetTester tester) async {
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
  }

  Future<void> progress(WidgetTester tester, int value) async {
    await messenger.handlePlatformMessage(
      _channel.name,
      _channel.codec.encodeMethodCall(MethodCall('progress', value)),
      null,
    );
    await tester.pump();
  }

  testWidgets('a build without the updater hides both entry points', (
    tester,
  ) async {
    messenger.setMockMethodCallHandler(_channel, null);
    await open(tester);
    expect(find.text('Check for updates'), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
    expect(prefs.containsKey(_lastCheck), isFalse);
  });

  testWidgets(
    'iOS never contacts the APK channel',
    (tester) async {
      await open(tester);
      await resume(tester);
      expect(calls, isEmpty);
      expect(find.text('Check for updates'), findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'Later dismisses just this version and leaves Settings available',
    (tester) async {
      await open(tester);
      expect(find.text('OpenGlucose 1.2.3'), findsOneWidget);
      expect(find.textContaining('13 MB'), findsOneWidget);
      expect(find.textContaining('Allow installs'), findsOneWidget);
      expect(count('check'), 1);
      expect(count('install'), 0);
      await tap(tester, 'Later');
      await resume(tester);
      expect(count('check'), 1, reason: 'at most once a day');
      await prefs.remove(_lastCheck);
      await resume(tester);
      expect(count('check'), 2);
      expect(find.byType(AlertDialog), findsNothing);
      await tap(tester, 'Check for updates');
      expect(find.text('OpenGlucose 1.2.3'), findsOneWidget);
      expect(find.text('Check GitHub daily'), findsOneWidget);
      await tap(tester, 'Later');
      check = () => {..._offer, 'version': '1.2.4', 'permission': false};
      await prefs.remove(_lastCheck);
      await resume(tester);
      expect(find.text('OpenGlucose 1.2.4'), findsOneWidget);
      expect(find.textContaining('Allow installs'), findsNothing);
      expect(count('install'), 0);
    },
  );

  testWidgets(
    'an up-to-date check is quiet and opting out keeps manual updates',
    (tester) async {
      check = () => null;
      await open(tester);
      expect(count('check'), 1);
      expect(find.byType(AlertDialog), findsNothing);
      await tap(tester, 'Check for updates');
      expect(find.text('OpenGlucose is up to date.'), findsOneWidget);
      expect(find.text('Update'), findsNothing);
      await tap(tester, 'Check GitHub daily');
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isFalse,
      );
      await tap(tester, 'Close');
      check = () => _offer;
      await prefs.remove(_lastCheck);
      await resume(tester);
      expect(count('check'), 2);
      expect(find.byType(AlertDialog), findsNothing);
      await tap(tester, 'Check for updates');
      expect(find.text('Update'), findsOneWidget);
      expect(count('install'), 0);
    },
  );

  testWidgets('a late response cannot cover another route', (tester) async {
    final pending = Completer<Object?>();
    check = () => pending.future;
    await open(tester);
    expect(count('check'), 1);
    unawaited(
      Navigator.of(tester.element(find.byType(AndroidUpdateRow))).push<void>(
        MaterialPageRoute(builder: (_) => const Scaffold(body: Text('Setup'))),
      ),
    );
    await tester.pumpAndSettle();
    pending.complete(_offer);
    await tester.pumpAndSettle();
    expect(find.text('Setup'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('Settings shares an automatic check that is still running', (
    tester,
  ) async {
    final pending = Completer<Object?>();
    check = () => pending.future;
    await open(tester);
    await tester.tap(find.text('Check for updates'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(count('check'), 1);
    pending.complete(_offer);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Check GitHub daily'), findsOneWidget);
    expect(find.text('Update'), findsOneWidget);
  });

  testWidgets('closing a failed automatic update does not skip that release', (
    tester,
  ) async {
    install = () => throw PlatformException(code: 'unavailable');
    await open(tester);
    await tap(tester, 'Update');
    await tap(tester, 'Close');
    await prefs.remove(_lastCheck);
    await resume(tester);
    expect(find.text('Update'), findsOneWidget);
    expect(count('install'), 1);
  });

  testWidgets('denied permission can be retried and progress follows Update', (
    tester,
  ) async {
    install = () => 'denied';
    await open(tester);
    await tap(tester, 'Update');
    expect(calls.last.method, 'install');
    expect(calls.last.arguments, '1.2.3');
    expect(find.textContaining('Installation is off'), findsOneWidget);
    final pending = Completer<String>();
    install = () => pending.future;
    await tester.tap(find.text('Update'));
    await tester.pump();
    expect(count('install'), 2);
    expect(find.text('Update'), findsNothing);
    await progress(tester, 46);
    expect(find.textContaining('46%'), findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      .46,
    );
    await progress(tester, 100);
    expect(find.text('Verifying update…'), findsOneWidget);
    pending.complete('installed');
    await tester.pumpAndSettle();
    expect(find.text('OpenGlucose is up to date.'), findsOneWidget);
    expect(count('cancel'), 0);
  });

  testWidgets('cancel stops the transfer and ignores late callbacks', (
    tester,
  ) async {
    final pending = Completer<String>();
    install = () => pending.future;
    await open(tester);
    await tester.tap(find.text('Update'));
    await tester.pump();
    await tap(tester, 'Cancel');
    expect(find.byType(AlertDialog), findsNothing);
    expect(count('cancel'), 1);
    await progress(tester, 85);
    pending.complete('cancelled');
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(count('install'), 1);
  });

  testWidgets(
    'offline checks are silent except in Settings and offer a retry',
    (tester) async {
      check = () => throw PlatformException(code: 'unavailable');
      await open(tester);
      expect(find.byType(AlertDialog), findsNothing);
      await tap(tester, 'Check for updates');
      expect(find.textContaining('Couldn’t check GitHub'), findsOneWidget);
      check = () => _offer;
      await tap(tester, 'Try again');
      expect(count('install'), 0);
      install = () => throw PlatformException(code: 'unavailable');
      await tap(tester, 'Update');
      expect(
        find.textContaining('Your current app is unchanged'),
        findsOneWidget,
      );
      await tap(tester, 'Try again');
      expect(count('install'), 1, reason: 'retry needs fresh confirmation');
      expect(find.text('Update'), findsOneWidget);
      install = () => 'cancelled';
      await tap(tester, 'Update');
      expect(find.text('Update'), findsOneWidget);
      expect(find.textContaining('up to date'), findsNothing);
    },
  );
}
