import 'dart:collection';
import 'dart:convert';

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health/health.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/app_controller.dart';
import 'package:openglucose/src/demo_driver.dart';
import 'package:openglucose/src/healthkit_export.dart';
import 'package:openglucose/src/health_state_store.dart';
import 'package:openglucose/src/integrations_settings_pane.dart';
import 'package:openglucose/src/mock_scenarios.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _lastSyncedKey = 'openHealth.healthExport.lastSyncedMs';
const _watermarkKey = 'openHealth.healthExport.watermarkMs';
const _progressKey = 'openHealth.healthExport.progress.v1';

Widget _localizedApp(Widget child, {Locale locale = const Locale('en')}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  );
}

/// In-memory exporter so the opt-in / sync-state logic can be exercised on the
/// test host (HealthKit itself is iOS-only).
class _FakeExporter implements GlucoseExporter {
  _FakeExporter({this.supported = true, this.authorized = true});

  bool supported;
  bool authorized;
  int authorizationCalls = 0;
  int exportCalls = 0;
  final List<CgmReading> exported = <CgmReading>[];
  final List<DateTime?> sinceValues = <DateTime?>[];
  final Queue<HealthExportResult> scriptedResults = Queue<HealthExportResult>();

  @override
  bool get isSupported => supported;

  @override
  Future<bool> requestAuthorization() async {
    authorizationCalls += 1;
    return authorized;
  }

  @override
  Future<HealthExportResult> export(
    List<CgmReading> readings, {
    DateTime? since,
  }) async {
    exportCalls += 1;
    sinceValues.add(since);
    if (scriptedResults.isNotEmpty) {
      return scriptedResults.removeFirst();
    }
    if (!supported) {
      return const HealthExportResult(status: HealthExportStatus.notSupported);
    }
    if (!authorized) {
      return const HealthExportResult(status: HealthExportStatus.notAuthorized);
    }
    final pending = readings
        .where(
          (r) =>
              r.recordedAt != null &&
              (since == null || r.recordedAt!.isAfter(since)),
        )
        .toList();
    if (pending.isEmpty) {
      return const HealthExportResult(status: HealthExportStatus.noData);
    }
    exported.addAll(pending);
    DateTime? latest;
    for (final r in pending) {
      final at = r.recordedAt!;
      if (latest == null || at.isAfter(latest)) {
        latest = at;
      }
    }
    return HealthExportResult(
      status: HealthExportStatus.ok,
      written: pending.length,
      latestReadingAt: latest,
    );
  }
}

class _MemoryHealthStateStore implements HealthStateStore {
  final Map<String, String> values = <String, String>{};
  String? failOnKey;

  @override
  String? getString(String key) => values[key];

  @override
  Future<void> initialize() async {}

  @override
  Future<void> remove(String key) async {
    values.remove(key);
  }

  @override
  Future<void> setString(String key, String value) async {
    if (key == failOnKey) throw StateError('Synthetic storage failure.');
    values[key] = value;
  }
}

class _FakeHealth extends Health {
  _FakeHealth({required List<bool> writeOutcomes})
    : _writeOutcomes = Queue<bool>.of(writeOutcomes) {
    const channel = MethodChannel('openglucose/healthkit_glucose');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'write');
      final fields = call.arguments as Map<Object?, Object?>;
      expect(fields.keys, unorderedEquals(['timeUs', 'mgdl']));
      writtenAt.add(
        DateTime.fromMicrosecondsSinceEpoch(fields['timeUs']! as int),
      );
      writtenValues.add(fields['mgdl']! as double);
      if (writtenAt.length == denyAtWrite) {
        throw PlatformException(code: 'denied');
      }
      return _writeOutcomes.isEmpty || _writeOutcomes.removeFirst();
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  }

  int? denyAtWrite;
  final Queue<bool> _writeOutcomes;
  final List<DateTime> writtenAt = <DateTime>[];
  final List<double> writtenValues = <double>[];
  int configureCalls = 0;
  int authorizationCalls = 0;
  bool? writePermission = true;

  @override
  Future<void> configure() async {
    configureCalls += 1;
  }

  @override
  Future<bool?> hasPermissions(
    List<HealthDataType> types, {
    List<HealthDataAccess>? permissions,
  }) async {
    expect(types, [HealthDataType.BLOOD_GLUCOSE]);
    expect(permissions, [HealthDataAccess.WRITE]);
    return writePermission;
  }

  @override
  Future<bool> requestAuthorization(
    List<HealthDataType> types, {
    List<HealthDataAccess>? permissions,
  }) async {
    authorizationCalls += 1;
    return true;
  }
}

CgmReading _reading(double value, DateTime at) => CgmReading(
  valueMgdl: value,
  source: CgmRecordSource.vendor,
  recordedAt: at,
);

List<CgmReading> _rejectedReadings(DateTime at) => [
  const CgmReading(valueMgdl: 100, source: CgmRecordSource.vendor),
  _reading(100, DateTime.fromMillisecondsSinceEpoch(0)),
  _reading(100, DateTime.fromMillisecondsSinceEpoch(-1)),
  _reading(100, DateTime.now().add(const Duration(days: 1))),
  _reading(100, at).copyWith(isDisplayProvisional: true),
  _reading(100, at).copyWith(source: CgmRecordSource.raw),
  _reading(100, at).copyWith(source: CgmRecordSource.calibration),
  _reading(0, at),
  _reading(-1, at),
  _reading(double.nan, at),
  _reading(double.infinity, at),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  Future<SharedPreferences> prefs() => SharedPreferences.getInstance();

  HealthStateStore stateStore(SharedPreferences preferences) =>
      PreferencesHealthStateStore(preferences);

  test('enabling triggers authorization and persists opt-in', () async {
    final exporter = _FakeExporter();
    final preferences = await prefs();
    final controller = HealthExportController(
      preferences: preferences,
      healthStateStore: stateStore(preferences),
      service: exporter,
    )..initialize();

    expect(controller.enabled, isFalse);
    await controller.setEnabled(enabled: true);

    expect(exporter.authorizationCalls, 1);
    expect(controller.enabled, isTrue);

    // A fresh controller over the same prefs restores the opt-in.
    final restoredPreferences = await prefs();
    final restored = HealthExportController(
      preferences: restoredPreferences,
      healthStateStore: stateStore(restoredPreferences),
      service: _FakeExporter(),
    )..initialize();
    expect(restored.enabled, isTrue);
  });

  test('declined authorization leaves opt-in off', () async {
    final preferences = await prefs();
    final controller = HealthExportController(
      preferences: preferences,
      healthStateStore: stateStore(preferences),
      service: _FakeExporter(authorized: false),
    )..initialize();

    await controller.setEnabled(enabled: true);

    expect(controller.enabled, isFalse);
    expect(controller.statusMessage, isNotNull);
  });

  test(
    'completed iOS sheet cannot grant a denied or unknown write permission',
    () async {
      final health = _FakeHealth(writeOutcomes: [])..writePermission = false;
      final service = HealthKitExportService(
        health: health,
        supportCheck: () => true,
      );
      final controller = HealthExportController(
        preferences: await prefs(),
        healthStateStore: _MemoryHealthStateStore(),
        service: service,
      )..initialize();
      await controller.setEnabled(enabled: true);
      expect(health.authorizationCalls, 1);
      expect(controller.enabled, isFalse);
      health.writePermission = null;
      final denied = await service.export([_reading(100, DateTime.utc(2025))]);
      expect(denied.status, HealthExportStatus.notAuthorized);
      expect(health.authorizationCalls, 1);
      expect(health.writtenAt, isEmpty);
    },
  );

  test('syncNow writes readings and records last-synced time', () async {
    final exporter = _FakeExporter();
    final preferences = await prefs();
    final controller = HealthExportController(
      preferences: preferences,
      healthStateStore: stateStore(preferences),
      service: exporter,
    )..initialize();

    final now = DateTime(2026, 6, 22, 12);
    final readings = <CgmReading>[
      _reading(100, now.subtract(const Duration(minutes: 2))),
      _reading(110, now.subtract(const Duration(minutes: 1))),
    ];

    await controller.setEnabled(enabled: true);
    final result = await controller.syncNow(readings);

    expect(result.status, HealthExportStatus.ok);
    expect(result.written, 2);
    expect(exporter.exported, hasLength(2));
    expect(controller.lastSyncedAt, isNotNull);
    expect(controller.enabled, isTrue);
  });

  test(
    'sync progress stays in the restricted store and restores from it',
    () async {
      final preferences = await prefs();
      final restrictedStore = _MemoryHealthStateStore();
      final firstExporter = _FakeExporter();
      final firstController = HealthExportController(
        preferences: preferences,
        healthStateStore: restrictedStore,
        service: firstExporter,
      )..initialize();
      final firstReadingAt = DateTime.utc(2026, 6, 22, 12);

      await firstController.setEnabled(enabled: true);
      final firstResult = await firstController.syncNow(<CgmReading>[
        _reading(100, firstReadingAt),
      ]);

      expect(firstResult.status, HealthExportStatus.ok);
      expect(
        restrictedStore.values[_watermarkKey],
        firstReadingAt.millisecondsSinceEpoch.toString(),
      );
      final persistedLastSync = restrictedStore.values[_lastSyncedKey];
      expect(persistedLastSync, isNotNull);
      expect(preferences.containsKey(_watermarkKey), isFalse);
      expect(preferences.containsKey(_lastSyncedKey), isFalse);

      final restoredExporter = _FakeExporter();
      final restoredController = HealthExportController(
        preferences: preferences,
        healthStateStore: restrictedStore,
        service: restoredExporter,
      )..initialize();
      expect(
        restoredController.lastSyncedAt?.millisecondsSinceEpoch.toString(),
        persistedLastSync,
      );

      final secondReadingAt = firstReadingAt.add(const Duration(minutes: 1));
      final restoredResult = await restoredController.syncNow(<CgmReading>[
        _reading(100, firstReadingAt),
        _reading(110, secondReadingAt),
      ]);

      expect(restoredResult.status, HealthExportStatus.ok);
      expect(restoredResult.written, 1);
      expect(restoredExporter.sinceValues, hasLength(1));
      expect(
        restoredExporter.sinceValues.single!.isAtSameMomentAs(firstReadingAt),
        isTrue,
      );
      expect(preferences.containsKey(_watermarkKey), isFalse);
      expect(preferences.containsKey(_lastSyncedKey), isFalse);
    },
  );

  test('syncNow only exports readings newer than the last sync', () async {
    final exporter = _FakeExporter();
    final preferences = await prefs();
    final controller = HealthExportController(
      preferences: preferences,
      healthStateStore: stateStore(preferences),
      service: exporter,
    )..initialize();

    final base = DateTime(2026, 6, 22, 12);
    await controller.setEnabled(enabled: true);
    await controller.syncNow(<CgmReading>[_reading(100, base)]);
    expect(exporter.exported, hasLength(1));

    // Older / equal readings are not re-sent; only the strictly newer one is.
    final second = await controller.syncNow(<CgmReading>[
      _reading(100, base),
      _reading(120, base.add(const Duration(minutes: 1))),
    ]);

    expect(second.status, HealthExportStatus.ok);
    expect(second.written, 1);
    expect(exporter.exported, hasLength(2));
  });

  test('unsupported platform reports gracefully and stays off', () async {
    final preferences = await prefs();
    final controller = HealthExportController(
      preferences: preferences,
      healthStateStore: stateStore(preferences),
      service: _FakeExporter(supported: false),
    )..initialize();

    await controller.setEnabled(enabled: true);
    expect(controller.enabled, isFalse);

    final result = await controller.syncNow(<CgmReading>[
      _reading(100, DateTime(2026, 6, 22, 12)),
    ]);
    expect(result.status, HealthExportStatus.notSupported);
  });

  test('syncNow requires opt-in and performs no export while off', () async {
    final exporter = _FakeExporter();
    final preferences = await prefs();
    final controller = HealthExportController(
      preferences: preferences,
      healthStateStore: stateStore(preferences),
      service: exporter,
    )..initialize();

    final result = await controller.syncNow(<CgmReading>[
      _reading(100, DateTime(2026, 6, 22, 12)),
    ]);

    expect(result.status, HealthExportStatus.notAuthorized);
    expect(exporter.authorizationCalls, 0);
    expect(exporter.exportCalls, 0);
    expect(controller.enabled, isFalse);
  });

  test('writesAllowed false prevents authorization and export', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'openHealth.healthExport.enabled': true,
    });
    final exporter = _FakeExporter();
    final preferences = await prefs();
    final controller = HealthExportController(
      preferences: preferences,
      healthStateStore: stateStore(preferences),
      service: exporter,
      writesAllowed: false,
    )..initialize();

    expect(controller.enabled, isFalse);
    await controller.setEnabled(enabled: true);
    final result = await controller.syncNow(<CgmReading>[
      _reading(100, DateTime(2026, 6, 22, 12)),
    ]);

    expect(result.status, HealthExportStatus.notAuthorized);
    expect(exporter.authorizationCalls, 0);
    expect(exporter.exportCalls, 0);
    expect(controller.enabled, isFalse);
  });

  test('partial sync persists only the contiguous watermark', () async {
    final first = DateTime.utc(2026, 6, 22, 12);
    final second = first.add(const Duration(minutes: 1));
    final exporter = _FakeExporter()
      ..scriptedResults.add(
        HealthExportResult(
          status: HealthExportStatus.partial,
          written: 1,
          latestReadingAt: first,
        ),
      );
    final preferences = await prefs();
    final controller = HealthExportController(
      preferences: preferences,
      healthStateStore: stateStore(preferences),
      service: exporter,
    )..initialize();
    await controller.setEnabled(enabled: true);

    final partial = await controller.syncNow(<CgmReading>[
      _reading(100, first),
      _reading(110, second),
    ]);
    final retry = await controller.syncNow(<CgmReading>[
      _reading(100, first),
      _reading(110, second),
    ]);

    expect(partial.status, HealthExportStatus.partial);
    expect(exporter.sinceValues, <DateTime?>[null, first]);
    expect(retry.status, HealthExportStatus.ok);
    expect(retry.written, 1);
  });

  test(
    'controller sends only eligible samples and retries corrected data',
    () async {
      final exporter = _FakeExporter();
      final store = _MemoryHealthStateStore();
      final controller = HealthExportController(
        preferences: await prefs(),
        healthStateStore: store,
        service: exporter,
      )..initialize();
      await controller.setEnabled(enabled: true);
      final first = DateTime.utc(2025, 1, 1);
      final second = first.add(const Duration(minutes: 1));
      final confirmed = _reading(104, first);
      final rejected = _rejectedReadings(second);
      final empty = await controller.syncNow(rejected);
      expect(empty.status, HealthExportStatus.noData);
      expect(store.values[_watermarkKey], isNull);
      expect(exporter.exported, isEmpty);

      final mixed = await controller.syncNow([confirmed, ...rejected]);
      expect(mixed.written, 1);
      expect(exporter.exported, [confirmed]);
      expect(
        store.values[_watermarkKey],
        first.millisecondsSinceEpoch.toString(),
      );

      final corrected = _reading(109, second);
      final retry = await controller.syncNow([confirmed, corrected]);
      expect(retry.written, 1);
      expect(exporter.exported, [confirmed, corrected]);
      expect(
        store.values[_watermarkKey],
        second.millisecondsSinceEpoch.toString(),
      );
    },
  );

  test(
    'controller rejects cursors outside the confirmed write prefix',
    () async {
      final exporter = _FakeExporter();
      final store = _MemoryHealthStateStore();
      final controller = HealthExportController(
        preferences: await prefs(),
        healthStateStore: store,
        service: exporter,
      )..initialize();
      await controller.setEnabled(enabled: true);
      final first = DateTime.utc(2025, 1, 1);
      final next = first.add(const Duration(minutes: 1));
      final provisional = next.add(const Duration(minutes: 1));
      await controller.syncNow([_reading(100, first)]);
      for (final cursor in [
        first,
        next,
        provisional,
        DateTime.now().add(const Duration(days: 1)),
      ]) {
        exporter.scriptedResults.add(
          HealthExportResult(
            status: HealthExportStatus.partial,
            written: 1,
            latestReadingAt: cursor,
          ),
        );
        final result = await controller.syncNow([
          _reading(102, next),
          _reading(103, next),
          _reading(110, provisional).copyWith(isDisplayProvisional: true),
        ]);
        expect(result.status, HealthExportStatus.failed);
        expect(
          store.values[_watermarkKey],
          first.millisecondsSinceEpoch.toString(),
        );
        expect(exporter.sinceValues.last, first);
      }
    },
  );

  group('deferred glucose confirmations', () {
    final base = DateTime.utc(2025, 1, 1, 0, 0, 0, 0, 100);
    final first = _reading(102, base);
    final second = _reading(103, base.add(const Duration(microseconds: 100)));
    final third = _reading(104, base.add(const Duration(microseconds: 200)));
    final later = _reading(105, base.add(const Duration(minutes: 1)));
    final provisional = [
      first.copyWith(isDisplayProvisional: true),
      second.copyWith(isDisplayProvisional: true),
      third,
    ];
    late _MemoryHealthStateStore store;
    late SharedPreferences preferences;
    late _FakeHealth health;
    HealthExportController restore() => HealthExportController(
      preferences: preferences,
      healthStateStore: store,
      service: HealthKitExportService(health: health, supportCheck: () => true),
    )..initialize();

    setUp(() async {
      store = _MemoryHealthStateStore();
      preferences = await prefs();
      health = _FakeHealth(writeOutcomes: []);
    });

    test(
      'upgrading from 0.1.8 preserves precise retries without replay',
      () async {
        // Seed the prior build's storage format independently of today's writer.
        // All three synthetic samples fall within the same millisecond.
        const progress =
            '{"watermarkUs":1735689600000300,"deferredUs":[1735689600000100]}';
        await preferences.setBool('openHealth.healthExport.enabled', true);
        store.values['openHealth.healthExport.watermarkMs'] = '1735689600000';
        store.values['openHealth.healthExport.progress.v1'] = progress;
        final controller = restore();
        expect(controller.enabled, isTrue);
        expect(controller.pendingCount([first, second, third]), 1);
        expect(store.values[_progressKey], progress);
        expect(health.writtenValues, isEmpty);
        final result = await controller.syncNow([first, second, third]);
        expect(result.status, HealthExportStatus.ok);
        expect(health.writtenValues, [102]);
        expect(restore().pendingCount([first, second, third]), 0);
      },
    );

    test('late readings inside a gap export once across restarts', () async {
      final start = first.copyWith(sensorMinute: 61);
      final middle = later.copyWith(sensorMinute: 62);
      final end = _reading(
        110,
        base.add(const Duration(minutes: 2)),
      ).copyWith(sensorMinute: 63, source: CgmRecordSource.broadcast);
      final initial = restore();
      await initial.setEnabled(enabled: true);
      expect((await initial.syncNow([end, start])).written, 2);
      expect(health.writtenAt, [base.toLocal(), end.recordedAt!.toLocal()]);
      expect(restore().pendingCount([end, start]), 0);
      final provisional = middle.copyWith(isDisplayProvisional: true);
      expect((await restore().syncNow([start, provisional, end])).written, 0);

      final full = [start, middle, end];
      final restored = restore();
      expect(restored.pendingCount(full), 1);
      expect((await restored.syncNow(full)).written, 1);
      expect(health.writtenAt.last, middle.recordedAt!.toLocal());
      expect(restore().pendingCount(full), 0);
      expect((await restore().syncNow(full)).status, HealthExportStatus.noData);
      expect(health.writtenAt, hasLength(3));
      expect(jsonDecode(store.values[_progressKey]!), {
        'watermarkUs': end.recordedAt!.microsecondsSinceEpoch,
        'deferredUs': <int>[],
      });
    });

    test(
      'new gaps start at a visible cursor, never reopening an old export',
      () async {
        final controller = restore();
        await controller.setEnabled(enabled: true);
        final end = _reading(106, base.add(const Duration(minutes: 2)));
        final newest = _reading(110, base.add(const Duration(minutes: 4)));
        final missing = _reading(108, base.add(const Duration(minutes: 3)));
        await controller.syncNow([first, later, end]);
        // The next snapshot omits an already written reading and a new one.
        await restore().syncNow([first, end, newest]);
        expect(restore().pendingCount([later, missing]), 1);
        await restore().syncNow([later, missing]);
        expect(health.writtenValues, [102, 105, 106, 110, 108]);
        expect(restore().pendingCount([later, missing]), 0);
      },
    );

    test('a partial write opens only gaps before the saved cursor', () async {
      final initial = restore();
      await initial.setEnabled(enabled: true);
      final end = _reading(106, base.add(const Duration(minutes: 2)));
      final newest = _reading(110, base.add(const Duration(minutes: 4)));
      health._writeOutcomes.addAll([true, true, false]);
      final result = await initial.syncNow([newest, end, first]);
      expect(result.status, HealthExportStatus.partial);
      expect(result.latestReadingAt, end.recordedAt);
      expect(jsonDecode(store.values[_progressKey]!), {
        'watermarkUs': end.recordedAt!.microsecondsSinceEpoch,
        'deferredUs': [later.recordedAt!.microsecondsSinceEpoch],
      });
      await restore().setEnabled(enabled: false);
      await restore().setEnabled(enabled: true);
      expect(restore().pendingCount([first, later, end, newest]), 1);
      expect((await restore().syncNow([first, later, end])).written, 0);
      expect((await restore().syncNow([end, newest])).written, 1);
    });

    test('clock shifts and sensor resets do not create retries', () async {
      final initial = restore();
      await initial.setEnabled(enabled: true);
      final start = first.copyWith(sensorMinute: 60);
      final reset = _reading(
        106,
        base.add(const Duration(minutes: 2)),
      ).copyWith(sensorMinute: 1);
      final shifted = _reading(
        110,
        base.add(const Duration(minutes: 4, seconds: 10)),
      ).copyWith(sensorMinute: 3);
      expect((await initial.syncNow([reset, start, shifted])).written, 3);
      expect(jsonDecode(store.values[_progressKey]!), {
        'watermarkUs': shifted.recordedAt!.microsecondsSinceEpoch,
        'deferredUs': <int>[],
      });
      expect(restore().pendingCount([later]), 0);
    });

    test(
      'older confirmations survive restart, incomplete history and partial writes',
      () async {
        final initial = restore();
        await initial.setEnabled(enabled: true);
        expect(initial.pendingCount(provisional), 1);
        expect((await initial.syncNow(provisional)).written, 1);
        expect(initial.pendingCount(provisional), 0);
        expect(preferences.containsKey(_progressKey), isFalse);
        expect(jsonDecode(store.values[_progressKey]!), {
          'watermarkUs': third.recordedAt!.microsecondsSinceEpoch,
          'deferredUs': [
            first.recordedAt!.microsecondsSinceEpoch,
            second.recordedAt!.microsecondsSinceEpoch,
          ],
        });
        // Neither provisional record is present in this snapshot.
        expect((await initial.syncNow([third, later])).written, 1);
        final latest = store.values[_watermarkKey];
        final confirmed = [first, second, third, later];
        final retry = restore();
        expect(retry.pendingCount(confirmed), 2);
        health._writeOutcomes.addAll([true, false]);
        final partial = await retry.syncNow(confirmed);
        expect(partial.status, HealthExportStatus.partial);
        expect(partial.latestReadingAt, first.recordedAt);
        expect(store.values[_watermarkKey], latest);

        final finalRetry = restore();
        expect(finalRetry.pendingCount(confirmed), 1);
        expect((await finalRetry.syncNow(confirmed)).written, 1);
        expect(store.values[_watermarkKey], latest);
        expect(restore().pendingCount(confirmed), 0);
        expect(
          (await restore().syncNow(confirmed)).status,
          HealthExportStatus.noData,
        );
        // The second reading was attempted twice, once unsuccessfully.
        expect(health.writtenValues, [104, 105, 102, 103, 103]);
      },
    );

    test(
      'same-time confirmed samples close a provisional slot without replay',
      () async {
        final controller = restore();
        await controller.setEnabled(enabled: true);
        await controller.syncNow([first, ...provisional]);
        expect(restore().pendingCount([first, second, third]), 1);
        await restore().syncNow([first, second, third]);
        expect(health.writtenValues, [102, 104, 103]);
        expect(restore().pendingCount([first, second, third]), 0);
      },
    );

    test(
      'opt-out removes deferred timestamps and retains precise progress',
      () async {
        final controller = restore();
        await controller.setEnabled(enabled: true);
        await controller.syncNow(provisional);
        await controller.setEnabled(enabled: false);
        expect(jsonDecode(store.values[_progressKey]!), {
          'watermarkUs': third.recordedAt!.microsecondsSinceEpoch,
          'deferredUs': <int>[],
        });
        await restore().setEnabled(enabled: true);
        expect(restore().pendingCount([first, second, third, later]), 1);
      },
    );

    test(
      'interrupted opt-out completes before new consent can persist',
      () async {
        final controller = restore();
        await controller.setEnabled(enabled: true);
        await controller.syncNow(provisional);
        store.failOnKey = _progressKey;
        await controller.setEnabled(enabled: false);
        expect(restore().enabled, isFalse);
        await restore().setEnabled(enabled: true);
        expect(restore().enabled, isFalse);
        store.failOnKey = null;
        await restore().setEnabled(enabled: true);
        expect(restore().enabled, isTrue);
        expect(restore().pendingCount([first, second, third]), 0);
      },
    );

    test(
      'atomic progress survives interruption before the legacy mirror',
      () async {
        final previous = DateTime.utc(2024, 12, 31);
        store.values[_watermarkKey] = previous.millisecondsSinceEpoch
            .toString();
        final controller = restore();
        await controller.setEnabled(enabled: true);
        store.failOnKey = _watermarkKey;
        final result = await controller.syncNow([
          _reading(100, previous),
          ...provisional,
        ]);
        expect(result.status, HealthExportStatus.failed);
        expect(controller.lastSyncedAt, isNull);
        expect(health.writtenValues, [104]);
        store.failOnKey = null;
        final restored = restore();
        expect(restored.pendingCount([first, second, third]), 2);
        await restored.syncNow([first, second, third]);
        expect(health.writtenValues, [104, 102, 103]);
        // A rollback can have advanced the old cursor after this upgrade.
        final legacyTime = DateTime.utc(2025, 1, 2);
        store.values[_watermarkKey] = legacyTime.millisecondsSinceEpoch
            .toString();
        expect(restore().pendingCount([_reading(105, legacyTime)]), 0);
      },
    );

    test('denied writes clear retries and require a new opt-in', () async {
      final controller = restore();
      await controller.setEnabled(enabled: true);
      await controller.syncNow(provisional);
      health.writePermission = false;
      final denied = await controller.syncNow([first, third]);
      expect(denied.status, HealthExportStatus.notAuthorized);
      expect(restore().enabled, isFalse);
      expect(health.writtenValues, [104]);
      health.writePermission = true;
      await restore().setEnabled(enabled: true);
      expect(restore().pendingCount([first, second, third]), 0);
    });

    test('failed progress save cannot present an up-to-date sync', () async {
      final controller = restore();
      await controller.setEnabled(enabled: true);
      store.failOnKey = _progressKey;
      final result = await controller.syncNow(provisional);
      expect(result.status, HealthExportStatus.failed);
      expect(controller.lastSyncedAt, isNull);
      expect(store.values[_watermarkKey], isNull);
      expect(controller.pendingCount(provisional), 1);
      expect(restore().pendingCount(provisional), 1);
    });

    test('malformed progress disables export without overwriting it', () async {
      const invalid = '{"watermarkUs":100,"deferredUs":[101]}';
      store.values[_progressKey] = invalid;
      final controller = restore();
      await controller.setEnabled(enabled: true);
      expect(controller.enabled, isFalse);
      expect(controller.statusMessage, isNotNull);
      expect(health.configureCalls, 0);
      expect(store.values[_progressKey], invalid);
    });

    test('only the newest 32768 unresolved timestamps are retained', () async {
      final controller = restore();
      await controller.setEnabled(enabled: true);
      final readings = [
        for (var i = 0; i < 32769; i++)
          _reading(
            100,
            base.add(Duration(seconds: i)),
          ).copyWith(isDisplayProvisional: true),
        _reading(101, base.add(const Duration(days: 1))),
      ];
      expect((await controller.syncNow(readings)).written, 1);
      final restored = restore();
      expect(restored.enabled, isTrue);
      expect(restored.pendingCount([first]), 0);
      expect(
        restored.pendingCount([
          readings[1].copyWith(isDisplayProvisional: false),
        ]),
        1,
      );
      expect(
        restored.pendingCount([
          readings[32768].copyWith(isDisplayProvisional: false),
        ]),
        1,
      );
      // A full retry list must not permanently block later backfills.
      final end = readings.last.recordedAt!;
      final newest = _reading(104, end.add(const Duration(minutes: 2)));
      final gap = _reading(103, end.add(const Duration(minutes: 1)));
      await restored.syncNow([readings.last, newest]);
      expect(restore().pendingCount([gap]), 1);
      expect(
        restore().pendingCount([
          readings[1].copyWith(isDisplayProvisional: false),
        ]),
        0,
      );
    });
  });

  test('a failed cursor save retries the exact same sample inputs', () async {
    final health = _FakeHealth(writeOutcomes: []);
    final preferences = await prefs();
    final store = _MemoryHealthStateStore();
    HealthExportController restore() => HealthExportController(
      preferences: preferences,
      healthStateStore: store,
      service: HealthKitExportService(health: health, supportCheck: () => true),
    )..initialize();
    final at = DateTime.utc(2025, 1, 1, 0, 0, 0, 0, 7);
    final later = at.add(const Duration(microseconds: 1));
    final samples = [_reading(105, at), _reading(106.5, later)];
    final first = restore();
    await first.setEnabled(enabled: true);
    store.failOnKey = _progressKey;
    expect((await first.syncNow(samples)).status, HealthExportStatus.failed);
    store.failOnKey = null;
    final retry = restore();
    final result = await retry.syncNow([
      _reading(106.5, later.toLocal()),
      _reading(105, at.toLocal()),
    ]);
    expect(result.status, HealthExportStatus.ok);
    expect(health.writtenAt, [
      at.toLocal(),
      later.toLocal(),
      at.toLocal(),
      later.toLocal(),
    ]);
    expect(health.writtenValues, [105, 106.5, 105, 106.5]);
    expect(restore().pendingCount(samples), 0);
  });

  test(
    'revocation with no pending data disables export without prompting',
    () async {
      final health = _FakeHealth(writeOutcomes: []);
      final controller = HealthExportController(
        preferences: await prefs(),
        healthStateStore: _MemoryHealthStateStore(),
        service: HealthKitExportService(
          health: health,
          supportCheck: () => true,
        ),
      )..initialize();
      await controller.setEnabled(enabled: true);
      health.writePermission = false;
      final result = await controller.syncNow([]);
      expect(result.status, HealthExportStatus.notAuthorized);
      expect(controller.enabled, isFalse);
      expect(controller.lastSyncedAt, isNull);
      expect(health.authorizationCalls, 0);
      expect(health.writtenAt, isEmpty);
    },
  );

  test(
    'revocation during export preserves completed timestamp groups',
    () async {
      final health = _FakeHealth(writeOutcomes: [])..denyAtWrite = 3;
      final controller = HealthExportController(
        preferences: await prefs(),
        healthStateStore: _MemoryHealthStateStore(),
        service: HealthKitExportService(
          health: health,
          supportCheck: () => true,
        ),
      )..initialize();
      await controller.setEnabled(enabled: true);
      final first = DateTime.utc(2025);
      final next = first.add(const Duration(minutes: 1));
      final readings = [
        _reading(101, first),
        _reading(102, next),
        _reading(103, next),
      ];
      final result = await controller.syncNow(readings);
      expect(result.status, HealthExportStatus.partial);
      expect(result.permissionRevoked, isTrue);
      expect(result.latestReadingAt, first);
      expect(controller.enabled, isFalse);
      expect(health.authorizationCalls, 0);
      expect(controller.pendingCount(readings), 2);
    },
  );

  test(
    'service skips ineligible samples without a permission prompt',
    () async {
      final health = _FakeHealth(writeOutcomes: []);
      final service = HealthKitExportService(
        health: health,
        supportCheck: () => true,
      );
      final result = await service.export(
        _rejectedReadings(DateTime.utc(2025)),
      );

      expect(result.status, HealthExportStatus.noData);
      expect(result.latestReadingAt, isNull);
      expect(health.configureCalls, 1);
      expect(health.authorizationCalls, 0);
      expect(health.writtenAt, isEmpty);
    },
  );

  test(
    'service writes original confirmed glucose from each sensor source',
    () async {
      final health = _FakeHealth(writeOutcomes: []);
      final service = HealthKitExportService(
        health: health,
        supportCheck: () => true,
      );
      final since = DateTime.utc(2025);
      final first = since.add(const Duration(minutes: 1));
      final second = since.add(const Duration(minutes: 2));
      final third = since.add(const Duration(minutes: 3));
      final result = await service.export([
        _reading(120.5, third).copyWith(source: CgmRecordSource.broadcast),
        _reading(99, since),
        ..._rejectedReadings(since.add(const Duration(minutes: 4))),
        _reading(101.5, first),
        _reading(110.5, second).copyWith(source: CgmRecordSource.standard),
      ], since: since);

      expect(result.status, HealthExportStatus.ok);
      expect(result.latestReadingAt, third);
      expect(result.written, 3);
      expect(health.writtenValues, [101.5, 110.5, 120.5]);
      expect(health.writtenAt, [
        first.toLocal(),
        second.toLocal(),
        third.toLocal(),
      ]);
    },
  );

  test(
    'service sorts writes and stops at the first failed timestamp',
    () async {
      final first = DateTime.utc(2026, 6, 22, 12);
      final second = first.add(const Duration(minutes: 1));
      final third = second.add(const Duration(minutes: 1));
      final health = _FakeHealth(writeOutcomes: <bool>[true, false]);
      final service = HealthKitExportService(
        health: health,
        supportCheck: () => true,
      );

      final result = await service.export(<CgmReading>[
        _reading(120, third),
        _reading(100, first),
        _reading(110, second),
      ]);

      expect(result.status, HealthExportStatus.partial);
      expect(result.written, 1);
      expect(result.latestReadingAt, first);
      expect(health.writtenAt, <DateTime>[first.toLocal(), second.toLocal()]);
    },
  );

  test('service does not advance midway through a timestamp group', () async {
    final first = DateTime.utc(2026, 6, 22, 12);
    final second = first.add(const Duration(minutes: 1));
    final health = _FakeHealth(writeOutcomes: <bool>[true, false]);
    final service = HealthKitExportService(
      health: health,
      supportCheck: () => true,
    );

    final result = await service.export(<CgmReading>[
      _reading(100, first),
      _reading(101, first),
      _reading(110, second),
    ]);

    expect(result.status, HealthExportStatus.partial);
    expect(result.written, 1);
    expect(result.latestReadingAt, isNull);
    expect(health.writtenAt, <DateTime>[first.toLocal(), first.toLocal()]);
  });

  testWidgets('sync button stays disabled until the user opts in', (
    tester,
  ) async {
    final preferences = await prefs();
    final healthExport = HealthExportController(
      preferences: preferences,
      healthStateStore: stateStore(preferences),
      service: _FakeExporter(),
    )..initialize();
    final appController = CgmAppController(
      preferences: preferences,
      driver: DemoCgmDriver(),
    );
    await tester.pumpWidget(
      _localizedApp(
        IntegrationsSettingsPane(
          healthExport: healthExport,
          controller: appController,
        ),
      ),
    );

    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Sync now'))
          .onPressed,
      isNull,
    );

    await healthExport.setEnabled(enabled: true);
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Sync now'))
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('simulated data explains and disables Apple Health writes', (
    tester,
  ) async {
    final preferences = await prefs();
    final healthExport = HealthExportController(
      preferences: preferences,
      service: _FakeExporter(),
      writesAllowed: false,
    )..initialize();
    final appController = CgmAppController(
      preferences: preferences,
      driver: DemoCgmDriver(),
    );
    await tester.pumpWidget(
      _localizedApp(
        IntegrationsSettingsPane(
          healthExport: healthExport,
          controller: appController,
        ),
      ),
    );

    expect(
      find.textContaining('disabled while using simulated or mock sensor data'),
      findsOneWidget,
    );
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged,
      isNull,
    );
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Sync now'))
          .onPressed,
      isNull,
    );
  });

  testWidgets('Apple Health receives only presentation-safe history', (
    tester,
  ) async {
    final preferences = await prefs();
    final exporter = _FakeExporter();
    final healthExport = HealthExportController(
      preferences: preferences,
      healthStateStore: stateStore(preferences),
      service: exporter,
    )..initialize();
    final appController = CgmAppController(
      preferences: preferences,
      driver: DemoCgmDriver(initialScenario: MockScenario.multiSensorHistory),
    );
    await appController.initialize();
    await appController.connect(MockScenarioCatalog.sensor);
    await healthExport.setEnabled(enabled: true);

    expect(appController.snapshot!.history, hasLength(108));
    expect(appController.visibleHistory, hasLength(60));

    await tester.pumpWidget(
      _localizedApp(
        IntegrationsSettingsPane(
          healthExport: healthExport,
          controller: appController,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('60 readings'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Sync now'));
    await tester.pumpAndSettle();

    expect(exporter.exported, hasLength(60));
    expect(
      exporter.exported.every((reading) => (reading.sensorMinute ?? -1) >= 60),
      isTrue,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    appController.dispose();
  });

  testWidgets('renders Apple Health consent controls in Simplified Chinese', (
    tester,
  ) async {
    final preferences = await prefs();
    final healthExport = HealthExportController(
      preferences: preferences,
      healthStateStore: stateStore(preferences),
      service: _FakeExporter(),
    )..initialize();
    final appController = CgmAppController(
      preferences: preferences,
      driver: DemoCgmDriver(),
    );
    await tester.pumpWidget(
      _localizedApp(
        IntegrationsSettingsPane(
          healthExport: healthExport,
          controller: appController,
        ),
        locale: const Locale('zh'),
      ),
    );

    expect(find.text('集成'), findsOneWidget);
    expect(find.text('导出到 Apple 健康'), findsOneWidget);
    expect(find.text('从未同步'), findsOneWidget);
    expect(find.text('立即同步'), findsOneWidget);
  });

  testWidgets('does not expose unexpected export detail in Chinese UI', (
    tester,
  ) async {
    final preferences = await prefs();
    final exporter = _FakeExporter()
      ..scriptedResults.add(
        const HealthExportResult(
          status: HealthExportStatus.failed,
          message: 'internal exporter detail',
        ),
      );
    final healthExport = HealthExportController(
      preferences: preferences,
      healthStateStore: stateStore(preferences),
      service: exporter,
    )..initialize();
    await healthExport.setEnabled(enabled: true);
    final appController = CgmAppController(
      preferences: preferences,
      driver: DemoCgmDriver(),
    );
    await tester.pumpWidget(
      _localizedApp(
        IntegrationsSettingsPane(
          healthExport: healthExport,
          controller: appController,
        ),
        locale: const Locale('zh'),
      ),
    );

    await tester.tap(find.widgetWithText(FilledButton, '立即同步'));
    await tester.pumpAndSettle();

    expect(find.text('无法完成 Apple 健康导出。'), findsOneWidget);
    expect(find.text('internal exporter detail'), findsNothing);
  });
}
