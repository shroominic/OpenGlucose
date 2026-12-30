import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum HealthChartKind {
  sleep,
  workout,
  nutrition,
  water,
  caffeine,
  activeEnergy,
  basalEnergy,
  steps,
  distance,
  exerciseTime,
  flights,
  heartRate,
  restingHeartRate,
  heartRateVariability,
  respiratoryRate,
  oxygenSaturation,
  weight,
  bodyFat,
  mindful
  ;

  bool get hasQuantity => switch (this) {
    sleep || workout || mindful => false,
    _ => true,
  };
}

/// A temporary period or quantity. The native adapters use the same canonical
/// units on both platforms. No source or device identifiers cross the channel.
@immutable
class HealthChartSample {
  const HealthChartSample({
    required this.start,
    required this.end,
    this.metric,
    this.value,
    this.food,
  });

  final DateTime start;
  final DateTime end;
  final String? metric;
  final double? value;
  final String? food;

  static const _nutrients = {
    'calories',
    'carbs',
    'protein',
    'fat',
    'sugar',
    'fiber',
  };
  static final _unsafeText = RegExp(
    r'[\u0000-\u001F\u007F-\u009F\u061C\u200E\u200F\u2028-\u202E\u2066-\u2069]',
  );

  /// Keep the original edges of an overlapping period. Instant quantities
  /// belong to (from, until] and cannot extend beyond the requested clock.
  void validate(HealthChartKind kind, DateTime from, DateTime until) {
    const invalid = FormatException('Invalid health chart sample.');
    if (start.millisecondsSinceEpoch < 0 ||
        end.isBefore(start) ||
        !end.isAfter(from) ||
        end.isAfter(until)) {
      throw invalid;
    }
    if (!kind.hasQuantity) {
      if (!end.isAfter(start) ||
          metric != null ||
          value != null ||
          food != null) {
        throw invalid;
      }
      return;
    }
    final amount = value;
    if (amount == null || !amount.isFinite || amount < 0) throw invalid;
    if ((kind == HealthChartKind.bodyFat ||
            kind == HealthChartKind.oxygenSaturation) &&
        amount > 100) {
      throw invalid;
    }
    if (kind != HealthChartKind.nutrition) {
      if (metric != kind.name || food != null) throw invalid;
      return;
    }
    if (!_nutrients.contains(metric)) throw invalid;
    final label = food;
    if (label != null &&
        (label.isEmpty ||
            label.length > 80 ||
            label.trim() != label ||
            _unsafeText.hasMatch(label))) {
      throw invalid;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is HealthChartSample &&
      other.start == start &&
      other.end == end &&
      other.metric == metric &&
      other.value == value &&
      other.food == food;

  @override
  int get hashCode => Object.hash(start, end, metric, value, food);
}

/// A read-only chart projection, never inserted into the user's journal.
class HealthChartEvent extends HealthEvent {
  HealthChartEvent({
    required super.id,
    required super.timestamp,
    required super.type,
    required super.source,
    required this.kind,
    required this.end,
    this.food,
    List<HealthChartSample> sleepIntervals = const [],
    List<HealthChartSample> samples = const [],
    super.payload,
    List<String> tags = const [],
  }) : sleepIntervals = List.unmodifiable(sleepIntervals),
       samples = List.unmodifiable(samples),
       super(tags: List.unmodifiable(tags));

  final HealthChartKind kind;
  final DateTime end;
  final List<HealthChartSample> samples;
  final String? food;

  /// Union of recorded sleep intervals, excluding breaks in the display span.
  /// Health Connect supplies the whole session when there are no stages.
  final List<HealthChartSample> sleepIntervals;

  late final Duration? sleepDuration = sleepIntervals.isEmpty
      ? null
      : sleepIntervals.fold<Duration>(
          Duration.zero,
          (sum, interval) => sum + interval.end.difference(interval.start),
        );

  /// Time between the unioned intervals, without inferring wakefulness.
  Duration get sleepGaps {
    final asleep = sleepDuration;
    if (asleep == null) return Duration.zero;
    return sleepIntervals.last.end.difference(sleepIntervals.first.start) -
        asleep;
  }
}

bool isHealthChartEvent(HealthEvent event) => event is HealthChartEvent;

abstract interface class HealthChartReader {
  bool get isSupported;
  DataSource get source;

  /// On iOS this only indicates that the permission sheet completed.
  Future<bool> authorize(Set<HealthChartKind> kinds);
  Future<bool> openSettings();
  Future<void> cancel(HealthChartKind kind);

  Future<List<HealthChartSample>> read(
    HealthChartKind kind, {
    required DateTime start,
    required DateTime end,
  });
}

class NativeHealthChartReader implements HealthChartReader {
  const NativeHealthChartReader();

  static const _channel = MethodChannel('openglucose/health_chart');
  static const _maxIntervals = 4096;

  @override
  bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);

  @override
  DataSource get source => defaultTargetPlatform == TargetPlatform.android
      ? DataSource.healthConnect
      : DataSource.appleHealth;

  @override
  Future<bool> openSettings() async {
    if (!isSupported || source != DataSource.healthConnect) return false;
    try {
      return await _channel.invokeMethod<bool>('openSettings') ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> cancel(HealthChartKind kind) async {
    if (!isSupported) return;
    await _channel.invokeMethod<bool>('cancel', {'kind': kind.name});
  }

  @override
  Future<bool> authorize(Set<HealthChartKind> kinds) async {
    if (!isSupported || kinds.isEmpty) return false;
    if (kinds.length > 1 && source != DataSource.appleHealth) return false;
    return await _channel.invokeMethod<bool>('authorize', {
          if (kinds.length == 1)
            'kind': kinds.single.name
          else
            'kinds': [for (final kind in kinds) kind.name],
        }) ??
        false;
  }

  @override
  Future<List<HealthChartSample>> read(
    HealthChartKind kind, {
    required DateTime start,
    required DateTime end,
  }) async {
    if (!isSupported) throw PlatformException(code: 'unavailable');
    final from = start.millisecondsSinceEpoch;
    final until = end.millisecondsSinceEpoch;
    if (from < 0 ||
        from >= until ||
        until - from > const Duration(hours: 24).inMilliseconds) {
      throw ArgumentError('Invalid health chart window.');
    }
    final result = await _channel.invokeMethod<Object?>('read', {
      'kind': kind.name,
      'startMs': from,
      'endMs': until,
    });
    if (result is! List<Object?> || result.length > _maxIntervals) {
      throw const FormatException('Invalid health chart response.');
    }
    // Validate the entire batch before it is made available for projection.
    return result
        .map((item) {
          const invalid = FormatException('Invalid health chart sample.');
          if (item is! Map<Object?, Object?> || item['kind'] != kind.name) {
            throw invalid;
          }
          final begin = item['startMs'];
          final finish = item['endMs'];
          if (begin is! int ||
              finish is! int ||
              begin < 0 ||
              begin > finish ||
              finish > until) {
            throw invalid;
          }
          final metric = item['metric'];
          final amount = item['value'];
          final label = item['food'];
          if (kind.hasQuantity) {
            final hasFood = item.containsKey('food');
            if (metric is! String ||
                amount is! num ||
                (hasFood && label is! String) ||
                item.length != (hasFood ? 6 : 5)) {
              throw invalid;
            }
          } else if (item.length != 3) {
            throw invalid;
          }
          final sample = HealthChartSample(
            start: DateTime.fromMillisecondsSinceEpoch(begin, isUtc: true),
            end: DateTime.fromMillisecondsSinceEpoch(finish, isUtc: true),
            metric: metric as String?,
            value: (amount as num?)?.toDouble(),
            food: label as String?,
          );
          sample.validate(kind, start, end);
          return sample;
        })
        .toList(growable: false);
  }
}
