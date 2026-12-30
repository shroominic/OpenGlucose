import 'dart:io';

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/src/health_state_store.dart';
import 'package:openglucose/src/health_state_store_io.dart';
import 'package:openglucose/src/healthkit_export.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _enabled = 'openHealth.healthConnectExport.enabled';
const _progress = 'openHealth.healthConnectExport.progress.v1';
const _lastSync = 'openHealth.healthConnectExport.lastSyncedMs';
const _privateMessage = 'synthetic provider details';

CgmReading _reading(int minute, {double value = 108}) => CgmReading(
  source: CgmRecordSource.vendor,
  valueMgdl: value,
  recordedAt: DateTime.utc(2025).add(Duration(minutes: minute)),
  sensorMinute: minute,
  rawValue: 200,
  qualifier: 2,
);

Map<String, Object> _sample(CgmReading reading) => {
  'timeMs': reading.recordedAt!.millisecondsSinceEpoch,
  'mgdl': reading.valueMgdl,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('openglucose/health_connect_glucose');
  const service = HealthConnectExportService();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];
  final writeReplies = <Object?>[];
  late SharedPreferences prefs;
  Object? authorize;
  Object? granted;

  List<MethodCall> writes() =>
      calls.where((call) => call.method == 'write').toList();

  Object? writeReply(MethodCall call) {
    if (writeReplies.isNotEmpty) return writeReplies.removeAt(0);
    final payload = call.arguments as Map<Object?, Object?>;
    return (payload['samples']! as List<Object?>).length;
  }

  HealthExportController controller({
    HealthStateStore? store,
    bool writesAllowed = true,
  }) {
    final result = HealthExportController(
      preferences: prefs,
      healthStateStore: store ?? PreferencesHealthStateStore(prefs),
      writesAllowed: writesAllowed,
    )..initialize();
    addTearDown(result.dispose);
    return result;
  }

  setUp(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    authorize = true;
    granted = true;
    calls.clear();
    writeReplies.clear();
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      final reply = switch (call.method) {
        'authorize' => authorize,
        'hasAuthorization' => granted,
        'write' => writeReply(call),
        _ => throw MissingPluginException(),
      };
      if (reply is PlatformException) throw reply;
      return reply;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  test('a missing minute uses Health Connect millisecond precision', () async {
    final initial = controller();
    await initial.setEnabled(enabled: true);
    final middle = _reading(62);
    final late = middle.copyWith(
      recordedAt: middle.recordedAt!.add(const Duration(microseconds: 900)),
    );
    expect((await initial.syncNow([_reading(61), _reading(63)])).written, 2);
    final full = [_reading(61), middle, late, _reading(63)];
    expect(controller().pendingCount(full), 1);
    expect((await controller().syncNow(full)).written, 1);
    expect(writes().last.arguments, {
      'samples': [_sample(middle)],
    });
    expect(controller().pendingCount(full), 0);
    expect(writes(), hasLength(2));
  });

  test('only enabling export can prompt, and only Sync now writes', () async {
    await prefs.setBool('openHealth.healthExport.enabled', true);
    await prefs.setBool('openHealth.healthConnectChart.v1.sleep', true);
    final export = controller();
    final data = [_reading(1)];
    expect(export.usesHealthConnect, isTrue);
    expect(export.enabled, isFalse);
    expect(
      (await export.syncNow(data)).status,
      HealthExportStatus.notAuthorized,
    );
    expect(calls, isEmpty);

    await export.setEnabled(enabled: true);
    expect(calls.single.method, 'authorize');
    expect(calls.single.arguments, isNull);
    expect(prefs.getBool(_enabled), isTrue);
    final restored = controller();
    expect(restored.enabled, isTrue);
    expect(calls, hasLength(1));

    expect((await restored.syncNow(data)).status, HealthExportStatus.ok);
    expect((await restored.syncNow(data)).status, HealthExportStatus.noData);
    expect(calls.map((call) => call.method), [
      'authorize',
      'hasAuthorization',
      'write',
      'hasAuthorization',
    ]);
    expect(calls[1].arguments, isNull);
    await restored.setEnabled(enabled: false);
    expect(controller().enabled, isFalse);
    expect(prefs.getBool('openHealth.healthExport.enabled'), isTrue);
    expect(prefs.getBool('openHealth.healthConnectChart.v1.sleep'), isTrue);
    expect(calls, hasLength(4));
  });

  test(
    'non-Android platforms and mock sessions never contact the writer',
    () async {
      final data = [_reading(1)];
      for (final platform in TargetPlatform.values) {
        if (platform == TargetPlatform.android) continue;
        debugDefaultTargetPlatformOverride = platform;
        expect(service.isSupported, isFalse);
        expect(await service.requestAuthorization(), isFalse);
        expect(
          (await service.export(data)).status,
          HealthExportStatus.notSupported,
        );
      }
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await prefs.setBool(_enabled, true);
      final mock = controller(writesAllowed: false);
      await mock.setEnabled(enabled: true);
      expect(mock.enabled, isFalse);
      expect(
        (await mock.syncNow(data)).status,
        HealthExportStatus.notAuthorized,
      );
      expect(calls, isEmpty);
    },
  );

  test(
    'denial and revoked access leave export disabled after restart',
    () async {
      final export = controller();
      final data = [_reading(1)];
      authorize = false;
      await export.setEnabled(enabled: true);
      expect(export.enabled, isFalse);
      expect(controller().enabled, isFalse);

      authorize = true;
      await export.setEnabled(enabled: true);
      granted = false;
      expect(
        (await export.syncNow(data)).status,
        HealthExportStatus.notAuthorized,
      );
      expect(export.enabled, isFalse);
      expect(controller().enabled, isFalse);
      expect(calls.map((call) => call.method), [
        'authorize',
        'authorize',
        'hasAuthorization',
      ]);
      expect(export.lastSyncedAt, isNull);
      expect(prefs.containsKey(_progress), isFalse);
    },
  );

  test(
    'revocation during insert disables writes without reopening consent',
    () async {
      final export = controller();
      await export.setEnabled(enabled: true);
      writeReplies.add(
        PlatformException(code: 'denied', message: _privateMessage),
      );
      final result = await export.syncNow([_reading(1)]);
      expect(result.status, HealthExportStatus.notAuthorized);
      expect(result.message, isNull);
      expect(export.statusMessage, isNot(contains(_privateMessage)));
      expect(controller().enabled, isFalse);
      expect(prefs.containsKey(_progress), isFalse);
      expect(calls.map((call) => call.method), [
        'authorize',
        'hasAuthorization',
        'write',
      ]);
    },
  );

  test(
    'provider unavailable or failing never leaks details or advances progress',
    () async {
      final export = controller();
      final data = [_reading(1)];
      final unavailable = PlatformException(
        code: 'unavailable',
        message: _privateMessage,
      );
      authorize = unavailable;
      await export.setEnabled(enabled: true);
      expect(export.enabled, isFalse);
      expect(export.statusMessage, isNot(contains(_privateMessage)));
      authorize = true;
      await export.setEnabled(enabled: true);
      granted = unavailable;
      expect(
        (await export.syncNow(data)).status,
        HealthExportStatus.notSupported,
      );
      expect(writes(), isEmpty);
      granted = true;
      writeReplies.add(
        PlatformException(
          code: 'write_failed',
          message: _privateMessage,
          details: _privateMessage,
        ),
      );
      final result = await export.syncNow(data);
      expect(result.status, HealthExportStatus.failed);
      expect(result.message, isNull);
      expect(export.statusMessage, isNot(contains(_privateMessage)));
      expect(export.busy, isFalse);
      expect(export.lastSyncedAt, isNull);
      expect(prefs.containsKey(_progress), isFalse);
      expect(controller().pendingCount(data), 1);
    },
  );

  test(
    'only confirmed original mg/dL and UTC milliseconds cross the channel',
    () async {
      final export = controller();
      await export.setEnabled(enabled: true);
      final first = _reading(1, value: 108.25);
      final second = _reading(2).copyWith(source: CgmRecordSource.standard);
      final third = _reading(3, value: 900).copyWith(
        source: CgmRecordSource.broadcast,
      );
      final epoch = DateTime.fromMillisecondsSinceEpoch(0);
      final future = DateTime.now().add(const Duration(days: 1));
      final data = [
        third,
        first,
        const CgmReading(valueMgdl: 100, source: CgmRecordSource.vendor),
        _reading(4).copyWith(recordedAt: epoch),
        _reading(5).copyWith(recordedAt: future),
        _reading(6).copyWith(isDisplayProvisional: true),
        _reading(7).copyWith(source: CgmRecordSource.raw),
        _reading(8).copyWith(source: CgmRecordSource.calibration),
        for (final value in [0.0, -1.0, double.nan, double.infinity, 900.01])
          _reading(9, value: value),
        second.copyWith(recordedAt: second.recordedAt!.toLocal()),
      ];
      expect(export.pendingCount(data), 3);
      final result = await export.syncNow(data);
      expect(result.status, HealthExportStatus.ok);
      expect(result.written, 3);
      expect(result.latestReadingAt, third.recordedAt);
      expect(writes().single.arguments, {
        'samples': [_sample(first), _sample(second), _sample(third)],
      });

      // The service must also filter safely when called without the controller.
      final since = await service.export(data, since: first.recordedAt);
      expect(since.written, 2);
      expect(writes().last.arguments, {
        'samples': [_sample(second), _sample(third)],
      });
    },
  );

  test(
    'one confirmed sample per millisecond uses the latest reading and last tie',
    () async {
      final export = controller();
      await export.setEnabled(enabled: true);
      final first = _reading(1);
      final latest = first.copyWith(
        valueMgdl: 112,
        recordedAt: first.recordedAt!.add(const Duration(microseconds: 900)),
      );
      final rows = [
        latest.copyWith(valueMgdl: 100),
        latest,
        first,
        latest.copyWith(valueMgdl: 126, isDisplayProvisional: true),
      ];
      expect(export.pendingCount(rows), 1);
      final result = await export.syncNow(rows);
      expect(result.written, 1);
      expect(result.latestReadingAt, latest.recordedAt);
      expect(writes().single.arguments, {
        'samples': [_sample(latest)],
      });
      expect(controller().pendingCount(rows), 0);
    },
  );

  test(
    'restricted progress survives restart and retries older confirmations once',
    () async {
      final dir = await Directory.systemTemp.createTemp('og-hc-progress-');
      addTearDown(() => dir.delete(recursive: true));
      Future<FileHealthStateStore> reopen() async {
        final store = FileHealthStateStore(
          legacyPreferences: prefs,
          directoryProvider: () async => dir,
        );
        await store.initialize();
        return store;
      }

      final earlier = _reading(1);
      final latest = _reading(2);
      final store = await reopen();
      const appleKey = 'openHealth.healthExport.watermarkMs';
      final appleCursor = DateTime.utc(
        2025,
        2,
      ).millisecondsSinceEpoch.toString();
      await store.setString(appleKey, appleCursor);
      final export = controller(store: store);
      await export.setEnabled(enabled: true);
      final result = await export.syncNow([
        earlier.copyWith(isDisplayProvisional: true),
        latest,
      ]);
      expect(result.written, 1);
      expect(writes().single.arguments, {
        'samples': [_sample(latest)],
      });
      expect(prefs.containsKey(_progress), isFalse);
      expect(prefs.containsKey(_lastSync), isFalse);

      final restoredStore = await reopen();
      expect(restoredStore.getString(appleKey), appleCursor);
      expect(restoredStore.getString(_progress), isNotNull);
      final restored = controller(store: restoredStore);
      expect(restored.enabled, isTrue);
      expect(
        restored.lastSyncedAt!.millisecondsSinceEpoch,
        export.lastSyncedAt!.millisecondsSinceEpoch,
      );
      final confirmed = [earlier, latest];
      expect(restored.pendingCount(confirmed), 1);
      expect((await restored.syncNow(confirmed)).written, 1);
      expect(writes().last.arguments, {
        'samples': [_sample(earlier)],
      });
      expect(controller(store: await reopen()).pendingCount(confirmed), 0);
    },
  );

  test(
    'cursor and deferred confirmations match provider milliseconds',
    () async {
      final export = controller();
      await export.setEnabled(enabled: true);
      final early = _reading(1);
      final late = _reading(2);
      CgmReading shifted(CgmReading row) => row.copyWith(
        recordedAt: row.recordedAt!.add(const Duration(microseconds: 900)),
      );
      await export.syncNow([early.copyWith(isDisplayProvisional: true), late]);
      final restored = controller();
      expect(restored.pendingCount([shifted(late)]), 0);
      final retry = await restored.syncNow([shifted(early), shifted(late)]);
      expect(retry.written, 1);
      expect(writes().last.arguments, {
        'samples': [_sample(early)],
      });
      expect(
        controller().pendingCount([early, shifted(early), shifted(late)]),
        0,
      );
    },
  );

  test(
    'revocation after a batch saves progress and withdraws consent',
    () async {
      final export = controller();
      await export.setEnabled(enabled: true);
      final rows = List.generate(502, _reading);
      writeReplies.addAll([500, PlatformException(code: 'denied')]);
      final result = await export.syncNow([
        rows.first.copyWith(isDisplayProvisional: true),
        ...rows.skip(1),
      ]);
      expect(result.status, HealthExportStatus.partial);
      expect(result.written, 500);
      expect(result.permissionRevoked, isTrue);
      expect(export.enabled, isFalse);
      expect(export.statusMessage, 'Health Connect access was not granted.');
      final restored = controller();
      expect(restored.enabled, isFalse);
      await restored.setEnabled(enabled: true);
      expect(restored.pendingCount(rows), 1);
      await restored.syncNow(rows);
      expect(writes().last.arguments, {
        'samples': [_sample(rows.last)],
      });
    },
  );

  test('invalid acknowledgements keep the entire batch pending', () async {
    final export = controller();
    await export.setEnabled(enabled: true);
    final rows = [_reading(1), _reading(2)];
    for (final invalid in [null, true, '2', -1, 0, 1, 3]) {
      writeReplies.add(invalid);
      final result = await export.syncNow(rows);
      expect(result.status, HealthExportStatus.failed);
      expect(result.written, 0);
      expect(result.latestReadingAt, isNull);
      expect(export.lastSyncedAt, isNull);
      expect(export.pendingCount(rows), 2);
      expect(prefs.containsKey(_progress), isFalse);
    }
    expect((await export.syncNow(rows)).written, 2);
    expect(controller().pendingCount(rows), 0);
  });

  test(
    'failed second batch resumes at the first unacknowledged sample',
    () async {
      final export = controller();
      await export.setEnabled(enabled: true);
      final rows = List.generate(1003, _reading);
      final history = rows.reversed.toList();
      writeReplies.addAll([
        500,
        PlatformException(code: 'write_failed', message: _privateMessage),
      ]);
      final partial = await export.syncNow(history);
      expect(partial.status, HealthExportStatus.partial);
      expect(partial.written, 500);
      expect(partial.latestReadingAt, rows[499].recordedAt);
      expect(partial.message, isNull);
      expect(export.statusMessage, isNot(contains(_privateMessage)));
      expect(writes(), hasLength(2));
      expect(writes().first.arguments, {
        'samples': rows.take(500).map(_sample).toList(),
      });

      final restored = controller();
      expect(restored.pendingCount(history), 503);
      final retry = await restored.syncNow(history);
      expect(retry.status, HealthExportStatus.ok);
      expect(retry.written, 503);
      expect(writes(), hasLength(4));
      expect(writes()[2].arguments, writes()[1].arguments);
      expect(writes()[2].arguments, {
        'samples': rows.sublist(500, 1000).map(_sample).toList(),
      });
      expect(writes().last.arguments, {
        'samples': rows.skip(1000).map(_sample).toList(),
      });
      expect(controller().pendingCount(history), 0);
    },
  );
}
