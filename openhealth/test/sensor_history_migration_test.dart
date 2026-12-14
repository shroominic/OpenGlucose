import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/src/health_state_store.dart';
import 'package:openglucose/src/health_state_store_io.dart';
import 'package:openglucose/src/sensor_history_migration.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _index = 'openHealth.sensorArchive';
const _first = 'openHealth.history.fixture-a';
const _second = 'openHealth.history.fixture-b';
const _archivePrefix = 'openHealth.history.archive.';

// Deliberate spacing, duplicate minutes and unknown fields catch lossy
// decode-and-reserialize migrations. No real device data is used.
const _history = '''
[
  {"valueMgdl": 111.5, "sensorMinute": 90, "extra": true},
  {"valueMgdl": 112, "sensorMinute": 90, "recordedAt": "2026-02-10T09:30:00.123456Z"}
]''';
const _otherHistory = '[{"valueMgdl": 125, "sensorMinute": 120}]';
const Map<String, Object> _implicit = {
  'storageKey': 'fixture-a',
  'startedAt': '2026-02-10T08:00:00Z',
  'readingCount': 2,
  'extra': 'keep',
};
const Map<String, Object> _explicit = {
  'id': 'session-b',
  'storageKey': 'fixture-b',
  'historyKey': _second,
  'readingCount': 1,
};

Map<String, String> _legacy() => {
  _index: jsonEncode([_implicit, _explicit]),
  _first: _history,
  _second: _otherHistory,
};

class _Store implements HealthStateStore {
  _Store(Map<String, String> saved, {this.interruptAt})
    : values = Map.of(saved);

  final Map<String, String> values;
  final int? interruptAt;
  final writes = <String>[];

  @override
  Future<void> initialize() async {}

  @override
  String? getString(String key) => values[key];

  @override
  Future<void> setString(String key, String value) async {
    writes.add(key);
    if (writes.length == interruptAt) throw StateError('Interrupted');
    values[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    writes.add(key);
    values.remove(key);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final recovery = throwsA(isA<SensorHistoryRecoveryRequired>());

  test(
    'a foreign archive cannot inherit an unqualified AiDEX history',
    () async {
      for (final entry in [_implicit, _explicit]) {
        final original = _legacy()
          ..[_index] = jsonEncode([
            {...entry, 'driverId': 'synthetic'},
          ]);
        final store = _Store(original);
        await expectLater(restoreSensorArchive(store), recovery);
        expect(store.writes, isEmpty);
        expect(store.values, original);
      }
    },
  );

  test(
    'implicit and explicit legacy pointers survive active slot reuse',
    () async {
      final store = _Store(_legacy());
      final sessions = await restoreSensorArchive(store);
      final first = sessions.first.historyKey;
      final second = sessions.last.historyKey;
      expect(first, startsWith(_archivePrefix));
      expect(second, startsWith(_archivePrefix));
      expect(first, isNot(second));
      expect(store.writes, [first, second, _index]);
      expect(store.values[_first], _history);
      expect(store.values[_second], _otherHistory);
      expect(jsonDecode(store.values[_index]!), [
        {..._implicit, 'id': sessions.first.id, 'historyKey': first},
        {..._explicit, 'historyKey': second},
      ]);

      await store.setString(_first, _otherHistory);
      await store.remove(_second);
      final reopened = _Store(store.values);
      final restored = await restoreSensorArchive(reopened);
      expect(restored.map((s) => s.readingCount), [2, 1]);
      expect(reopened.getString(restored.first.historyKey), _history);
      expect(reopened.getString(restored.last.historyKey), _otherHistory);
      expect(reopened.writes, isEmpty);
    },
  );

  for (final failure in ['first copy', 'second copy', 'index commit'].indexed) {
    test(
      'restart after interrupted ${failure.$2} reuses completed copies',
      () async {
        final original = _legacy();
        final store = _Store(original, interruptAt: failure.$1 + 1);
        await expectLater(restoreSensorArchive(store), recovery);
        for (final entry in original.entries) {
          expect(store.getString(entry.key), entry.value);
        }
        final completed = store.writes.take(failure.$1);
        final retry = _Store(store.values);
        final archived = await restoreSensorArchive(retry);
        expect(
          [...completed, ...retry.writes],
          [
            archived.first.historyKey,
            archived.last.historyKey,
            _index,
          ],
        );
        expect(retry.getString(archived.first.historyKey), _history);
        expect(retry.getString(archived.last.historyKey), _otherHistory);
        final reopened = _Store(retry.values);
        await restoreSensorArchive(reopened);
        expect(reopened.writes, isEmpty);
        expect(reopened.values, retry.values);
      },
    );
  }

  test(
    'conflicting bytes on retry leave both copies and the index intact',
    () async {
      final interrupted = _Store(_legacy(), interruptAt: 3);
      await expectLater(restoreSensorArchive(interrupted), recovery);
      final saved = interrupted.values..[_second] = ' $_otherHistory';
      final retry = _Store(saved);
      await expectLater(restoreSensorArchive(retry), recovery);
      expect(retry.writes, isEmpty);
      expect(retry.values, saved);
    },
  );

  test('current archives for the same hardware need no mutation', () async {
    final saved = {
      _index: jsonEncode([
        for (final id in ['a', 'b'])
          {..._explicit, 'id': id, 'historyKey': '$_archivePrefix$id'},
      ]),
      '${_archivePrefix}a': _otherHistory,
      '${_archivePrefix}b': '[{"valueMgdl": 120}]',
    };
    final store = _Store(saved);
    final sessions = await restoreSensorArchive(store);
    expect(sessions.map((s) => s.id), ['a', 'b']);
    expect(store.writes, isEmpty);
    expect(store.values, saved);
  });

  for (final invalid in <String, String?>{
    'missing': null,
    'shorter than the index': _otherHistory,
    'corrupt': '[{"valueMgdl": 100}, {}]',
  }.entries) {
    const key = '${_archivePrefix}current';
    final saved = {
      _index: jsonEncode([
        _implicit,
        {..._explicit, 'historyKey': key, 'readingCount': 2},
      ]),
      _first: _history,
      if (invalid.value case final String blob) key: blob,
    };
    test('migration stops if an indexed archive is ${invalid.key}', () async {
      final store = _Store(saved);
      await expectLater(restoreSensorArchive(store), recovery);
      expect(store.writes, isEmpty);
      expect(store.values, saved);
    });

    test(
      'native validation stops if an indexed blob is ${invalid.key}',
      () async {
        final root = await Directory.systemTemp.createTemp(
          'archive-validation-',
        );
        addTearDown(() => root.delete(recursive: true));
        SharedPreferences.setMockInitialValues({});
        final preferences = await SharedPreferences.getInstance();
        FileHealthStateStore open() => FileHealthStateStore(
          legacyPreferences: preferences,
          directoryProvider: () async => root,
        );
        final store = open();
        await store.initialize();
        for (final entry in saved.entries) {
          await store.setString(entry.key, entry.value);
        }
        await expectLater(restoreSensorArchive(store), recovery);
        final reopened = open();
        await reopened.initialize();
        for (final entry in saved.entries) {
          expect(reopened.getString(entry.key), entry.value);
        }
        expect(reopened.getString(key), invalid.value);
        await reopened.setString(key, _history);
        final sessions = await restoreSensorArchive(reopened);
        expect(sessions, hasLength(2));
        expect(reopened.getString(sessions.first.historyKey), _history);
        expect(sessions.last.historyKey, key);
      },
    );
  }

  final invalidRows = <String, Object?>{
    'non-object entry': null,
    'missing storage key': {'id': 'missing'},
    'invalid timestamp': {..._explicit, 'endedAt': 'unreadable'},
    'duplicate identity': _implicit,
    'unrelated key': {..._explicit, 'historyKey': 'openHealth.lastSensor'},
    'empty archive suffix': {..._explicit, 'historyKey': _archivePrefix},
    'fractional reading count': {..._explicit, 'readingCount': 1.5},
    'negative reading count': {..._explicit, 'readingCount': -1},
    'incomplete history': {..._explicit, 'readingCount': 2},
  };
  for (final invalid in {
    for (final row in invalidRows.entries)
      row.key: _legacy()..[_index] = jsonEncode([_implicit, row.value]),
    'truncated manifest': _legacy()..[_index] = '[${jsonEncode(_implicit)},',
    'missing history': _legacy()..remove(_second),
    'shared archive key': _legacy()
      ..[_index] = jsonEncode([
        for (final id in ['a', 'b'])
          {..._explicit, 'id': id, 'historyKey': '${_archivePrefix}shared'},
      ])
      ..['${_archivePrefix}shared'] = _otherHistory,
  }.entries) {
    test('invalid archive blocks all writes on ${invalid.key}', () async {
      final store = _Store(invalid.value);
      await expectLater(restoreSensorArchive(store), recovery);
      expect(store.writes, isEmpty);
      expect(store.values, invalid.value);
    });
  }

  for (final invalid in <String, String>{
    'partial JSON': '[{"valueMgdl": 100},',
    'missing value': '[{"valueMgdl": 100}, {}]',
    'non-object row': '[{"valueMgdl": 100}, false]',
    'invalid timestamp':
        '[{"valueMgdl": 100}, {"valueMgdl": 101, "recordedAt": "invalid"}]',
    'unknown source':
        '[{"valueMgdl": 100}, {"valueMgdl": 101, "source": "unknown"}]',
  }.entries) {
    test(
      'a history with ${invalid.key} cannot be partially restored',
      () async {
        final saved = _legacy()..[_second] = invalid.value;
        final store = _Store(saved);
        expect(() => decodeSensorHistory(invalid.value), recovery);
        await expectLater(restoreSensorArchive(store), recovery);
        expect(store.writes, isEmpty);
        expect(store.values, saved);
      },
    );
  }
}
