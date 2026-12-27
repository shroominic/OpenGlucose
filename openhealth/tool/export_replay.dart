import 'dart:convert';
import 'dart:io';

import 'package:cgm_core/cgm_core.dart';
import 'package:openglucose/src/display_preferences.dart';
import 'package:openglucose/src/sensor_archive_export.dart';
import 'package:openglucose/src/session_presentation.dart';

const replayVariable = 'OPENGLUCOSE_REPLAY_CSV';
const _invalid = FormatException('Cannot replay this OpenGlucose export.');

/// Read only the exports explicitly selected for this process, one per line.
/// Never pass these paths as build arguments or package them as test fixtures.
List<List<CgmReading>> loadExportReplays({
  required DateTime end,
  int warmupMinutes = 60,
}) {
  final paths = Platform.environment[replayVariable] ?? '';
  try {
    return [
      for (final path in const LineSplitter().convert(paths))
        if (path.isNotEmpty)
          parseExportCsv(
            File(path).readAsStringSync(),
            end: end,
            warmupMinutes: warmupMinutes,
          ),
    ];
  } catch (_) {
    // I/O exceptions can contain the private file name.
    throw _invalid;
  }
}

/// Parse one unmodified active or archived export. Only time differences
/// survive. No session fields, identifiers or original dates leave the parser.
List<CgmReading> parseExportCsv(
  String csv, {
  required DateTime end,
  int warmupMinutes = 60,
}) {
  try {
    final lines = const LineSplitter().convert(
      csv.replaceFirst(RegExp(r'^\uFEFF'), ''),
    );
    if (lines.isEmpty) throw _invalid;
    final header = lines.first.split(',');
    final withActivities = header.length > activeSensorCsvColumns.length;
    if (![activeSensorCsvColumns, archivedSensorCsvColumns].any(
      (base) =>
          [
            ...base,
            if (withActivities) ...sensorActivityCsvColumns,
          ].join(',') ==
          lines.first,
    )) {
      throw _invalid;
    }
    final readings = <CgmReading>[];
    DateTime? start;
    for (final line in lines.skip(1)) {
      if (line.isEmpty) continue;
      // The app writes only numbers, ISO timestamps, booleans and enum names.
      final fields = line.split(',');
      if (fields.length != header.length) throw _invalid;
      if (withActivities) {
        final kind = fields[activeSensorCsvColumns.length];
        if (kind == 'activity') continue;
        if (kind != 'reading') throw _invalid;
      }
      if (fields[5].isEmpty) continue;
      start ??= DateTime.tryParse(fields[1]);
      final at = DateTime.parse(fields[5]);
      if (!at.isUtc ||
          (readings.isNotEmpty && at.isBefore(readings.last.recordedAt!))) {
        throw _invalid;
      }
      final reading = CgmReading(
        recordedAt: at,
        valueMgdl: double.parse(fields[6]),
        source: CgmRecordSource.values.byName(fields[8]),
        sensorMinute: fields[9].isEmpty ? null : int.parse(fields[9]),
        isDisplayProvisional: bool.parse(fields[12]),
      );
      if (reading.isChartReading(const DisplayPreferences())) {
        readings.add(reading);
      }
    }
    final visible = readingsAfterWarmup(
      readings,
      sessionStart: start,
      warmupMinutes: warmupMinutes,
    );
    if (visible.isEmpty) return const [];
    final shift = end.toUtc().difference(visible.last.recordedAt!);
    return List.unmodifiable([
      for (final reading in visible)
        reading.copyWith(recordedAt: reading.recordedAt!.add(shift)),
    ]);
  } catch (_) {
    // Parsing errors must not echo a row, a value or an original timestamp.
    throw _invalid;
  }
}
