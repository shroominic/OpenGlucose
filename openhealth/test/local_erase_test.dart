import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/local_erase.dart';
import 'package:openglucose/src/local_erase_io.dart';
import 'package:openglucose/src/sensor_archive_share_file_io.dart';

void main() {
  group('cold-start erase', () {
    late Directory support;
    late Directory product;
    late Directory exports;
    late File history;
    late LocalErase erase;
    var cleared = 0;

    setUp(() async {
      support = await Directory.systemTemp.createTemp('erase-test-');
      product = await Directory('${support.path}/OpenGlucose').create();
      exports = await Directory('${support.path}/temp').create();
      history = await File(
        '${product.path}/RestrictedHealthState/HistoryBlobs/test.blob.previous',
      ).create(recursive: true);
      erase = LocalErase(support);
      cleared = 0;
    });
    tearDown(() => support.delete(recursive: true));

    Future<bool> boot() => LocalErase(support).finish(
      clearSettings: () async {
        cleared++;
      },
      clearExports: () => clearStaleArchivedSensorShareFiles(
        temporaryDirectoryPath: exports.path,
        strict: true,
      ),
    );

    test(
      'no intent, unfinished intent and damaged intent cannot erase',
      () async {
        expect(await boot(), isFalse);
        final partial = await File(
          '${product.path}/erase-v1.pending.next',
        ).writeAsString('openglucose-erase-v1');
        expect(await boot(), isFalse);
        await partial.writeAsString('invalid');
        await partial.rename('${product.path}/erase-v1.pending');
        await expectLater(boot(), throwsStateError);
        expect(history.existsSync(), isTrue);
        expect(cleared, 0);
      },
    );

    test(
      'erases all scoped stores and temporary shares exactly once',
      () async {
        final files = [
          history,
          for (final child in [
            'HealthDatabase/openhealth_journal.db',
            'HealthDatabase/openhealth_health.db-wal',
            'RestrictedNativeState/restricted-native-state.json.next',
          ])
            await File('${product.path}/$child').create(recursive: true),
          for (final child in ['share_plus', 'openglucose-export-test'])
            await File(
              '${exports.path}/$child/example',
            ).create(recursive: true),
        ];
        final keep = await File('${exports.path}/other.csv').create();
        final unrelated = await File('${product.path}/other').create();
        await erase.request();
        await expectLater(erase.request(), throwsStateError);
        expect(files.every((f) => f.existsSync()), isTrue);
        expect(await boot(), isTrue);
        expect(files.any((f) => f.existsSync()), isFalse);
        expect(keep.existsSync() && unrelated.existsSync(), isTrue);
        await history.create(recursive: true);
        expect(await boot(), isFalse);
        expect(cleared, 1);
        expect(history.existsSync(), isTrue);
      },
    );

    test('retains intent on failed credential and export cleanup', () async {
      await erase.request();
      await expectLater(
        erase.finish(
          clearSettings: () async => throw StateError('secure store locked'),
          clearExports: () async => fail('must stop on credential failure'),
        ),
        throwsStateError,
      );
      await exports.delete();
      await expectLater(boot(), throwsA(isA<FileSystemException>()));
      expect(history.existsSync(), isTrue);
      await exports.create();
      expect(await boot(), isTrue);
      expect(history.existsSync(), isFalse);
    });

    test('never follows a redirected store or export directory', () async {
      final target = await Directory('${support.path}/other').create();
      final keep = await File('${target.path}/keep').create();
      final redirect = await Link(
        '${product.path}/HealthDatabase',
      ).create(target.path);
      await Link('${exports.path}/share_plus').create(target.path);
      await erase.request();
      await expectLater(boot(), throwsStateError);
      expect(cleared, 0);
      await redirect.delete();
      expect(await boot(), isTrue);
      expect(keep.existsSync(), isTrue);
    });
  });

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('erase is cancellable and needs explicit consent ($locale)', (
      tester,
    ) async {
      final strings = lookupAppLocalizations(locale);
      tester.view.physicalSize = const Size(360, 660);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var attempts = 0;
      var accepted = 0;
      var allowed = false;
      var busy = false;
      final pending = Completer<void>();
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: LocalEraseTile(
              allowed: () => allowed,
              exportBusy: () => busy,
              request: () {
                attempts++;
                return pending.future;
              },
              onAccepted: () => accepted++,
            ),
          ),
        ),
      );
      Future<void> tap(String label) async {
        final target = find.text(label);
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await tap(strings.eraseLocal);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await tap(strings.eraseConsent);
      await tap(strings.cancel);
      expect(attempts, 0);
      await tap(strings.eraseLocal);
      await tap(strings.eraseConsent);
      await tap(strings.eraseConfirm);
      expect(find.text(strings.eraseFailed), findsOneWidget);
      expect(attempts, 0);
      allowed = true;
      busy = true;
      await tap(strings.eraseConsent);
      await tap(strings.eraseConfirm);
      expect(attempts, 0);
      expect(find.text(strings.eraseFailed), findsOneWidget);
      busy = false;
      await tap(strings.eraseConsent);
      await tap(strings.eraseConfirm);
      expect(attempts, 1);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      expect(accepted, 0);
      pending.complete();
      await tester.pumpAndSettle();
      expect(accepted, 1);
      expect(tester.takeException(), isNull);
    });
  }
}
