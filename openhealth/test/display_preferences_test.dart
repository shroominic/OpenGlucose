import 'package:cgm_core/cgm_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/src/app_controller.dart';
import 'package:openglucose/src/demo_driver.dart';
import 'package:openglucose/src/display_preferences.dart';
import 'package:openglucose/src/onboarding/onboarding_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('the display and analytics share the default reference range', () {
    const display = DisplayPreferences();
    expect(display.targetLabel, '70–120');
    expect(display.targetRange.lowMgdl, 70);
    expect(display.targetRange.highMgdl, 120);
    final mmol = display.copyWith(unit: GlucoseUnit.mmolL);
    expect(mmol.targetLabel, '3.9–6.7');
    expect(mmol.targetLowMgdl, 70);
    expect(mmol.targetHighMgdl, 120);
  });

  test('missing or invalid bounds keep unrelated display settings', () {
    for (final (low, high) in <(Object?, Object?)>[
      (null, null),
      (0, 150),
      (120, 120),
      (130, 90),
      (double.nan, 150),
      (80, double.infinity),
      ('80', 150),
      (80, '150'),
    ]) {
      final prefs = DisplayPreferences.fromJson({
        'chartStyle': 'dots',
        'calibrationOffset': 3,
        'targetLowMgdl': low,
        'targetHighMgdl': high,
      });
      expect(prefs.targetLabel, '70–120');
      expect(prefs.chartStyle, ChartStyle.dots);
      expect(prefs.calibrationOffset, 3);
    }
    expect(
      DisplayPreferences.fromJson({'targetLowMgdl': 85}).targetLabel,
      '85–120',
    );
    expect(
      DisplayPreferences.fromJson({'targetHighMgdl': 160}).targetLabel,
      '70–160',
    );
  });

  const displayKey = 'openHealth.displayPreferences';
  const legacyLow = 'openHealth.onboarding.targetLowMgdl';
  const legacyHigh = 'openHealth.onboarding.targetHighMgdl';

  test(
    'an upgrade preserves an explicit 70–180 range without rewriting it',
    () async {
      const previous =
          '{"targetLowMgdl":70,"targetHighMgdl":180,"unit":"mmolL"}';
      SharedPreferences.setMockInitialValues({
        displayKey: previous,
        legacyLow: 80.0,
        legacyHigh: 140.0,
      });
      final preferences = await SharedPreferences.getInstance();
      final controller = CgmAppController(
        preferences: preferences,
        driver: DemoCgmDriver(),
      );
      addTearDown(controller.dispose);
      await controller.initialize();
      expect(controller.displayPreferences.targetLabel, '3.9–10.0');
      final onboarding = OnboardingStore(preferences);
      expect(onboarding.targetLowMgdl, 70);
      expect(onboarding.targetHighMgdl, 180);
      expect(preferences.getString(displayKey), previous);
    },
  );

  test('older onboarding bounds survive startup and a partial edit', () async {
    const previous = '{"chartStyle":"candles"}';
    SharedPreferences.setMockInitialValues({
      displayKey: previous,
      legacyLow: 80.0,
      legacyHigh: 165.0,
    });
    final preferences = await SharedPreferences.getInstance();
    final controller = CgmAppController(
      preferences: preferences,
      driver: DemoCgmDriver(),
    );
    addTearDown(controller.dispose);
    await controller.initialize();
    expect(controller.displayPreferences.targetLabel, '80–165');
    expect(preferences.getString(displayKey), previous);
    final onboarding = OnboardingStore(preferences);
    await onboarding.complete(targetHighMgdl: 155);
    expect(onboarding.targetLowMgdl, 80);
    expect(onboarding.targetHighMgdl, 155);
    expect(
      preferences.getString(displayKey),
      contains('"chartStyle":"candles"'),
    );
    expect(preferences.containsKey(legacyLow), isFalse);
    expect(preferences.containsKey(legacyHigh), isFalse);
  });
}
