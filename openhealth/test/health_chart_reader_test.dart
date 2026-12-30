import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/src/health_chart.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('openglucose/health_chart');
  const reader = NativeHealthChartReader();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final until = DateTime.utc(2026, 3, 8, 15);
  final from = until.subtract(const Duration(hours: 24));
  final startMs = from.millisecondsSinceEpoch;
  final endMs = until.millisecondsSinceEpoch;
  final valid = <String, Object>{
    'kind': 'sleep',
    'startMs': startMs - 1000,
    'endMs': startMs + 2000,
  };
  final calls = <MethodCall>[];
  Object? response;

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    calls.clear();
    response = null;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      final result = response;
      if (result is PlatformException) throw result;
      return response;
    });
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(channel, null);
  });

  Future<List<HealthChartSample>> read([
    HealthChartKind kind = HealthChartKind.sleep,
  ]) => reader.read(kind, start: from, end: until);

  test('read requests contain only category and UTC epoch bounds', () async {
    response = [valid];
    final samples = await read();
    expect(calls.single.method, 'read');
    expect(calls.single.arguments, {
      'kind': 'sleep',
      'startMs': startMs,
      'endMs': endMs,
    });
    expect(samples.single.start.isUtc, isTrue);
    expect(samples.single.start.millisecondsSinceEpoch, startMs - 1000);
    expect(samples.single.end.millisecondsSinceEpoch, startMs + 2000);
    response = <Object>[];
    expect(await read(), isEmpty);
  });

  test('cancellation targets one category and sends no record data', () async {
    response = true;
    await reader.cancel(HealthChartKind.nutrition);
    expect(calls.single.method, 'cancel');
    expect(calls.single.arguments, {'kind': 'nutrition'});
  });

  test(
    'permission requests do not include write access or other types',
    () async {
      response = true;
      expect(await reader.authorize({HealthChartKind.workout}), isTrue);
      expect(calls.single.method, 'authorize');
      expect(calls.single.arguments, {'kind': 'workout'});
      response = null;
      expect(await reader.authorize({HealthChartKind.sleep}), isFalse);
      expect(calls.last.arguments, {'kind': 'sleep'});
    },
  );

  test('iOS sends one request with only the selected chart types', () async {
    response = true;
    const kinds = {
      HealthChartKind.nutrition,
      HealthChartKind.water,
      HealthChartKind.caffeine,
    };
    expect(await reader.authorize(kinds), isTrue);
    expect(calls.single.method, 'authorize');
    expect(calls.single.arguments, {
      'kinds': ['nutrition', 'water', 'caffeine'],
    });
    calls.clear();
    expect(await reader.authorize({}), isFalse);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(await reader.authorize(kinds), isFalse);
    expect(calls, isEmpty);
  });

  test('unsupported platforms never invoke the channel', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    expect(reader.isSupported, isFalse);
    expect(await reader.authorize({HealthChartKind.sleep}), isFalse);
    expect(await reader.openSettings(), isFalse);
    await expectLater(read(), throwsA(isA<PlatformException>()));
    expect(calls, isEmpty);
  });

  test('only Android can open Health Connect settings', () async {
    expect(reader.source, DataSource.appleHealth);
    expect(await reader.openSettings(), isFalse);
    expect(calls, isEmpty);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(reader.source, DataSource.healthConnect);
    expect(reader.isSupported, isTrue);
    response = true;
    expect(await reader.openSettings(), isTrue);
    expect(calls.single.method, 'openSettings');
    expect(calls.single.arguments, isNull);
    response = PlatformException(code: 'unavailable');
    expect(await reader.openSettings(), isFalse);
    response = null;
    expect(await reader.openSettings(), isFalse);
    response = false;
    expect(await reader.authorize({HealthChartKind.steps}), isFalse);
    expect(calls.last.arguments, {'kind': 'steps'});
    response = PlatformException(code: 'denied');
    await expectLater(
      read(HealthChartKind.steps),
      throwsA(isA<PlatformException>().having((e) => e.code, 'code', 'denied')),
    );
  });

  Map<String, Object> quantity(String kind) => {
    'kind': kind,
    'startMs': endMs,
    'endMs': endMs,
    'metric': kind,
    'value': 12,
  };

  test(
    'both adapters accept the same period and canonical metric rows',
    () async {
      for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
        debugDefaultTargetPlatformOverride = platform;
        for (final kind in HealthChartKind.values) {
          final name = kind.name;
          if (kind == HealthChartKind.nutrition) {
            const metrics = [
              'calories',
              'carbs',
              'protein',
              'fat',
              'sugar',
              'fiber',
            ];
            response = [
              for (final metric in metrics)
                {
                  ...quantity(name),
                  'metric': metric,
                  'value': 5.125,
                  if (metric != 'fiber') 'food': '测试 🍇',
                },
            ];
            final samples = await read(kind);
            expect(samples.map((s) => s.metric), metrics);
            expect(samples.first.food, '测试 🍇');
            expect(samples.last.food, isNull);
            expect(samples.last.value, 5.125);
          } else if (kind.hasQuantity) {
            response = [quantity(name)];
            final sample = (await read(kind)).single;
            expect(sample.start, until);
            expect(sample.end, until);
            expect(sample.value, 12.0);
            expect(sample.metric, name);
          } else {
            response = [
              {...valid, 'kind': name},
            ];
            final sample = (await read(kind)).single;
            expect(sample.metric, isNull);
            expect(sample.value, isNull);
            expect(sample.end.isAfter(sample.start), isTrue);
          }
          expect(calls.last.arguments, {
            'kind': name,
            'startMs': startMs,
            'endMs': endMs,
          });
        }
      }
    },
  );

  test('quantity rows require the correct metric, amount and bounds', () async {
    final point = quantity('water');
    for (final bad in [
      {...point, 'metric': 'steps'},
      {...point, 'metric': null},
      {...point, 'value': true},
      {...point, 'value': '200'},
      {...point, 'value': double.nan},
      {...point, 'value': double.infinity},
      {...point, 'value': -0.01},
      {...point, 'unit': 'oz'},
      {...point, 'food': 'A'},
      {...point, 'startMs': startMs, 'endMs': startMs},
      {...point, 'startMs': endMs + 1, 'endMs': endMs + 1},
      {...point}..remove('value'),
      {...point}..remove('metric'),
    ]) {
      response = [point, bad];
      await expectLater(read(HealthChartKind.water), throwsFormatException);
    }
    for (final kind in [
      HealthChartKind.oxygenSaturation,
      HealthChartKind.bodyFat,
    ]) {
      response = [
        {...quantity(kind.name), 'value': 0},
        {...quantity(kind.name), 'value': 100},
      ];
      expect((await read(kind)).map((s) => s.value), [0, 100]);
      response = [
        {...quantity(kind.name), 'value': 100.01},
      ];
      await expectLater(read(kind), throwsFormatException);
    }
  });

  test('reject invalid nutrients and unsafe or unbounded labels', () async {
    const kind = HealthChartKind.nutrition;
    final nutrient = {...quantity(kind.name), 'metric': 'carbs'};
    for (final bad in <Object?>[
      null,
      10,
      '',
      ' untrimmed',
      'trailing ',
      'two\nlines',
      'hidden\u0000text',
      'hidden\u009Ftext',
      'hidden\u2028text',
      'hidden\u202Etext',
      'hidden\u2066text',
      '🍇' * 41,
    ]) {
      response = [
        {...nutrient, 'food': bad},
      ];
      await expectLater(read(kind), throwsFormatException);
    }
    response = [
      {...nutrient, 'metric': 'caffeine'},
    ];
    await expectLater(read(kind), throwsFormatException);
    response = [
      {...nutrient, 'food': '🍇' * 40},
    ];
    expect((await read(kind)).single.food, hasLength(80));
  });

  test(
    'empty, reversed and oversized windows are rejected before reading',
    () async {
      for (final end in [
        from,
        from.subtract(const Duration(seconds: 1)),
        until.add(const Duration(milliseconds: 1)),
      ]) {
        await expectLater(
          reader.read(HealthChartKind.workout, start: from, end: end),
          throwsArgumentError,
        );
      }
      expect(calls, isEmpty);
    },
  );

  test(
    'reject malformed, mismatched, non-overlapping or oversized responses',
    () async {
      for (final bad in <Object?>[
        null,
        'invalid',
        [null],
        [
          valid,
          {...valid, 'kind': 'workout'},
        ],
        [
          {...valid, 'unexpected': 'invalid'},
        ],
        [
          {...valid, 'startMs': true},
        ],
        [
          {...valid, 'startMs': -1},
        ],
        [
          {...valid, 'startMs': startMs.toDouble()},
        ],
        [
          {...valid, 'endMs': startMs},
        ],
        [
          {...valid, 'startMs': startMs + 2000},
        ],
        [
          {...valid, 'startMs': startMs + 3000},
        ],
        [
          {...valid, 'endMs': endMs + 1},
        ],
        List.filled(4097, valid),
      ]) {
        response = bad;
        await expectLater(read(), throwsFormatException);
      }
    },
  );
}
