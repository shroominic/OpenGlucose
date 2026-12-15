import 'package:cgm_aidex/cgm_aidex.dart';
import 'package:cgm_ble/cgm_ble.dart';
import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/connection_diagnostics.dart';
import 'package:openglucose/src/glance_settings.dart';
import 'package:openglucose/src/glance_theme.dart';
import 'package:openglucose/src/session_presentation.dart';

const _fixture = CgmSessionSnapshot(
  stage: CgmSyncStage.error,
  statusText: 'fixture-private-status',
  lastError: 'fixture-private-message',
  sensor: DiscoveredSensor(
    driverId: 'fixture-private-driver',
    deviceId: 'fixture-private-id',
    displayName: 'fixture-private-name',
    storageKey: 'fixture-private-key',
    rssi: -40,
    capabilities: CgmCapabilities(),
  ),
  capabilities: CgmCapabilities(),
  metadata: {
    aidexSetupPhaseMetadataKey: AidexSetupPhase.subscribe,
    aidexSubscribeStepMetadataKey: AidexSubscribeStep.racp,
    aidexSubscribeAttemptMetadataKey: AidexSubscribeAttempt.recovery,
    bleFailureKindMetadataKey: 'bondRejected',
    bleFailureOperationMetadataKey: 'subscribe',
    bleFailureDiagnosticCodeMetadataKey: 'fixture-private-code',
    'serial': 'fixture-private-serial',
    'token': 'fixture-private-token',
  },
  diagnostics: [
    CgmDiagnosticItem(
      key: 'fixture-private-item',
      title: 'fixture-private-title',
    ),
  ],
);

Future<void> _show(
  WidgetTester tester,
  ConnectionDiagnostics details, {
  Locale locale = const Locale('en'),
  double scale = 1,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
      theme: glanceTheme(Brightness.dark),
      builder: (context, child) => MediaQuery.withClampedTextScaling(
        minScaleFactor: scale,
        maxScaleFactor: scale,
        child: child!,
      ),
      home: Scaffold(body: Center(child: ConnectionDiagnosticsButton(details))),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byType(ConnectionDiagnosticsButton));
  await tester.pumpAndSettle();
}

void main() {
  final l = lookupAppLocalizations(const Locale('en'));

  testWidgets('unverified revisions give guidance without disclosing version', (
    tester,
  ) async {
    final failure = BleFailure(
      kind: BleFailureKind.unexpected,
      operation: BleOperation.read,
      diagnosticCode: aidexUnsupportedRevisionCode,
    );
    final details = ConnectionDiagnostics.fromSnapshot(
      _fixture.copyWith(
        metadata: {
          ...failure.toMetadata(),
          aidexSetupPhaseMetadataKey: AidexSetupPhase.identity,
          'firmware': 'fixture-private-version',
        },
      ),
    )!;
    expect(failure.allowsAutomaticRetry, isFalse);
    expect(userMessageForBleFailure(failure), l.sensorRevisionUnsupported);
    expect(details.preview(l), isNot(contains('fixture-private')));
    expect(details.preview(l), isNot(contains(aidexUnsupportedRevisionCode)));
    await _show(tester, details);
    expect(find.text(l.sensorRevisionUnsupported), findsOneWidget);
    expect(find.text(l.diagnosticRetry), findsNothing);
  });

  test('the preview only includes version, platform, phase and coarse status', () {
    final details = ConnectionDiagnostics.fromSnapshot(_fixture)!;
    expect(
      details.preview(l),
      'OpenGlucose $appBuildLabel · Android\nLive update setup · Pairing incomplete',
    );

    final malformed = _fixture.copyWith(
      metadata: {
        aidexSetupPhaseMetadataKey: 'fixture-private-unrecognized',
        bleFailureKindMetadataKey: 'fixture-private-unrecognized',
        bleFailureOperationMetadataKey: 'fixture-private-unrecognized',
      },
    );
    expect(
      ConnectionDiagnostics.fromSnapshot(malformed)!.preview(l),
      'OpenGlucose $appBuildLabel · Android\nBluetooth connection · Couldn’t finish this step',
    );
  });

  test('a reconnect never reports the phase or outcome of the old attempt', () {
    final progress = _fixture.copyWith(
      stage: CgmSyncStage.connecting,
      historySync: const CgmHistorySyncState(inProgress: true),
      clearLastError: true,
    );
    expect(
      ConnectionDiagnostics.fromSnapshot(progress)!.preview(l),
      endsWith('Bluetooth connection · In progress'),
    );
  });

  test(
    'a driver without setup metadata falls back to its operation or stage',
    () {
      final stopped = _fixture.copyWith(
        metadata: {
          ...BleFailure(
            kind: BleFailureKind.operationTimedOut,
            operation: BleOperation.discoverServices,
            diagnosticCode: 'fixture-private',
          ).toMetadata(),
        },
      );
      expect(
        ConnectionDiagnostics.fromSnapshot(stopped)!.preview(l),
        endsWith('Bluetooth service check · Timed out'),
      );
      for (final entry in {
        CgmSyncStage.connecting: 'Bluetooth connection',
        CgmSyncStage.bonding: 'Pairing',
        CgmSyncStage.pairing: 'Pairing',
        CgmSyncStage.activating: 'Sensor setup',
        CgmSyncStage.syncing: 'History sync',
      }.entries) {
        final progress = stopped.copyWith(
          stage: entry.key,
          clearLastError: true,
        );
        expect(
          ConnectionDiagnostics.fromSnapshot(progress)!.preview(l),
          endsWith('${entry.value} · In progress'),
        );
      }
      expect(
        ConnectionDiagnostics.fromSnapshot(
          stopped.copyWith(
            stage: CgmSyncStage.disconnected,
            metadata: const {},
          ),
        )!.preview(l),
        endsWith('Bluetooth connection · Disconnected'),
      );
    },
  );

  test(
    'ready is quiet except while syncing and sensor moves keep their own guidance',
    () {
      final ready = _fixture.copyWith(stage: CgmSyncStage.ready);
      expect(ConnectionDiagnostics.fromSnapshot(ready), isNull);
      final syncing = ready.copyWith(
        historySync: const CgmHistorySyncState(inProgress: true),
      );
      expect(
        ConnectionDiagnostics.fromSnapshot(syncing)!.preview(l),
        endsWith('History sync · In progress'),
      );
      for (final key in [
        cgmBondTransferStateMetadataKey,
        cgmBondTransferDiagnosticMetadataKey,
      ]) {
        expect(
          ConnectionDiagnostics.fromSnapshot(
            _fixture.copyWith(
              metadata: {..._fixture.metadata, key: 'fixture-private'},
            ),
          ),
          isNull,
        );
      }
    },
  );

  testWidgets(
    'the sheet copies exactly the preview only after a deliberate tap',
    (tester) async {
      final copies = <String>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copies.add((call.arguments as Map)['text'] as String);
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );

      final details = ConnectionDiagnostics.fromSnapshot(_fixture)!;
      await _show(tester, details);
      expect(copies, isEmpty);
      expect(find.text(details.preview(l)), findsOneWidget);
      expect(find.textContaining('fixture-private'), findsNothing);
      expect(find.textContaining('OGSUP1'), findsNothing);
      expect(find.textContaining('only for your own sensor'), findsOneWidget);
      await tester.tap(find.text(l.diagnosticCopy));
      await tester.pumpAndSettle();
      expect(copies, [details.preview(l)]);
      expect(find.text(l.diagnosticCopied), findsOneWidget);
      await tester.tap(find.byTooltip(l.close));
      await tester.pumpAndSettle();
      expect(find.text(l.diagnosticCopied), findsNothing);
    },
  );

  testWidgets('clipboard denial is visible, redacted and retryable', (
    tester,
  ) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    var denied = true;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData' && denied) {
        throw PlatformException(
          code: 'fixture-private-code',
          message: 'fixture-private-message',
        );
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await _show(
      tester,
      const ConnectionDiagnostics.scan(BleFailureKind.permissionRequired),
    );
    expect(find.text(l.diagnosticAllow), findsOneWidget);
    await tester.ensureVisible(find.text(l.diagnosticCopy));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.diagnosticCopy));
    await tester.pumpAndSettle();
    expect(find.text(l.diagnosticCopyFailed), findsOneWidget);
    expect(find.textContaining('fixture-private'), findsNothing);
    denied = false;
    await tester.ensureVisible(find.text(l.diagnosticCopy));
    await tester.tap(find.text(l.diagnosticCopy));
    await tester.pumpAndSettle();
    expect(find.text(l.diagnosticCopied), findsOneWidget);
    expect(find.text(l.diagnosticCopyFailed), findsNothing);
  });

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets(
      'scan help fits a small screen with large text in ${locale.languageCode}',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 520));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        const details = ConnectionDiagnostics.scan(BleFailureKind.bluetoothOff);
        await _show(tester, details, locale: locale, scale: 1.8);
        final strings = lookupAppLocalizations(locale);
        expect(find.text(details.preview(strings)), findsOneWidget);
        expect(find.text(strings.diagnosticEnable), findsOneWidget);
        await tester.ensureVisible(find.text(strings.diagnosticCopy));
        await tester.pumpAndSettle();
        expect(find.text(strings.diagnosticCopy).hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
