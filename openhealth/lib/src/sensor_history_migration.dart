import 'dart:convert';

import 'package:cgm_core/cgm_core.dart';
import 'package:crypto/crypto.dart';

import 'health_state_store.dart';
import 'sensor_archive.dart';
import 'sensor_state.dart';

/// Native stores can check older sessions without keeping every file in RAM.
abstract interface class ArchiveHistoryValidator implements HealthStateStore {
  Future<void> validateArchivedHistories(Map<String, int> minimumCounts);
}

void validateSensorHistory(String? raw, int minimumCount) {
  final count = raw == null ? 0 : decodeSensorHistory(raw).length;
  if (count < minimumCount) throw const SensorHistoryRecoveryRequired();
}

/// A partial decode must never become the next saved history on reconnect.
List<CgmReading> decodeSensorHistory(String raw) {
  try {
    final rows = jsonDecode(raw) as List<dynamic>;
    return rows
        .map((row) {
          final json = row as Map<String, Object?>;
          final reading = CgmReading.fromJson(json);
          if (json['valueMgdl'] is! num ||
              !reading.valueMgdl.isFinite ||
              (json['recordedAt'] != null && reading.recordedAt == null)) {
            throw const SensorHistoryRecoveryRequired();
          }
          return reading;
        })
        .toList(growable: false);
  } catch (_) {
    // Parser errors can contain actual readings and device identifiers.
    throw const SensorHistoryRecoveryRequired();
  }
}

/// Older archive entries could still point to the mutable active slot.
/// Copy those bytes first, then switch all references in one metadata commit.
/// A retry reuses only identical copies. Current archives require no writes.
Future<List<ArchivedSensorSession>> restoreSensorArchive(
  HealthStateStore store,
) async {
  const indexKey = 'openHealth.sensorArchive';
  final raw = store.getString(indexKey);
  if (raw == null) return const [];
  try {
    final rows = (jsonDecode(raw) as List<dynamic>)
        .cast<Map<String, Object?>>();
    final sessions = <ArchivedSensorSession>[];
    final ids = <String>{};
    final destinations = <String>{};
    final copies = <String, String>{};
    final indexed = <String, int>{};
    var changed = false;
    for (final row in rows) {
      var session = ArchivedSensorSession.fromJson(row);
      if (session.storageKey.isEmpty ||
          session.id.isEmpty ||
          !ids.add(session.id) ||
          (row['readingCount'] != null && row['readingCount'] is! int) ||
          session.readingCount < 0 ||
          (row['startedAt'] != null && session.startedAt == null) ||
          (row['endedAt'] != null && session.endedAt == null) ||
          (row['lastReadingAt'] != null && session.lastReadingAt == null)) {
        throw const SensorHistoryRecoveryRequired();
      }
      if (session.historyKey == 'openHealth.history.${session.storageKey}') {
        // Only pre-registry releases wrote unqualified mutable pointers.
        if (session.driverId.isNotEmpty &&
            session.driverId != 'aidex' &&
            session.driverId != 'demo-aidex') {
          throw const SensorHistoryRecoveryRequired();
        }
        final original = store.getString(session.historyKey);
        final count = original == null
            ? 0
            : decodeSensorHistory(original).length;
        if (session.readingCount > count) {
          throw const SensorHistoryRecoveryRequired();
        }
        final digest = sha256.convert(utf8.encode(session.id));
        final destination = 'openHealth.history.archive.legacy-$digest';
        final existing = store.getString(destination);
        if (existing != null && existing != original) {
          throw const SensorHistoryRecoveryRequired();
        }
        if (original != null && existing == null) {
          copies[destination] = original;
        }
        row['id'] = session.id;
        row['historyKey'] = destination;
        row['readingCount'] = count;
        session = ArchivedSensorSession.fromJson(row);
        changed = true;
      } else {
        indexed[session.historyKey] = session.readingCount;
      }
      final standard =
          session.historyKey.startsWith('openHealth.history.archive.') &&
          session.historyKey != 'openHealth.history.archive.';
      // A development build used a separate normalized archive namespace.
      // Accept only the exact owning tuple. Never inspect raw protocol state.
      final normalized =
          session.driverId == 'cbio' &&
          session.historyKey ==
              'openHealth.history.normalized.v1.'
                  '${encodedSensorStateIdentity(session.driverId, session.storageKey)}.archive.${session.id}';
      if ((!standard && !normalized) || !destinations.add(session.historyKey)) {
        throw const SensorHistoryRecoveryRequired();
      }
      sessions.add(session);
    }
    if (store case final ArchiveHistoryValidator validator) {
      await validator.validateArchivedHistories(indexed);
    } else {
      for (final entry in indexed.entries) {
        validateSensorHistory(store.getString(entry.key), entry.value);
      }
    }
    for (final copy in copies.entries) {
      await store.setString(copy.key, copy.value);
      if (store.getString(copy.key) != copy.value) {
        throw const SensorHistoryRecoveryRequired();
      }
    }
    if (changed) {
      final updated = jsonEncode(rows);
      await store.setString(indexKey, updated);
      if (store.getString(indexKey) != updated) {
        throw const SensorHistoryRecoveryRequired();
      }
    }
    return sessions;
  } catch (_) {
    // Do not treat an unreadable index as empty. A later archive write
    // would otherwise replace every existing reference with one new entry.
    throw const SensorHistoryRecoveryRequired();
  }
}
