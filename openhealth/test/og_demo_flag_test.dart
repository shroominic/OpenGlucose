import 'package:cgm_aidex/cgm_aidex.dart';
import 'package:cgm_discovery/cgm_discovery.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/src/cgm_driver_registry.dart';
import 'package:openglucose/src/demo_driver.dart';
import 'package:openglucose/src/driver_factory_io.dart';
import 'package:openglucose/src/sensor_driver_policy.dart';

void main() {
  group('OG_DEMO driver selection', () {
    test(
      'selects DemoCgmDriver when OG_DEMO is set, real driver otherwise',
      () {
        final driver = buildPlatformDriver();

        // `kOgDemo` is a compile-time constant from --dart-define=OG_DEMO.
        // Run with `flutter test --dart-define=OG_DEMO=true` to exercise the
        // demo branch; without the define, production behavior is asserted.
        if (kOgDemo) {
          expect(driver, isA<DemoCgmDriver>());
        } else {
          final registry = driver as CgmDriverRegistry;
          expect(registry.registeredDriverIds, {'aidex'});
          expect(registry.driverFor('aidex'), isA<AidexSensorDriver>());
          expect(registry.policyFor('aidex'), same(SensorDriverPolicy.aidex));
          expect(registry.scanServiceUuids, AidexDiscovery.scanServiceUuids);
          expect(registry.usesUnfilteredScan, isTrue);
          for (final family in BetaSensorFamily.values) {
            expect(registry.betaFamilyFor(family.driverId), family);
            expect(registry.driverFor(family.driverId), isNull);
            expect(registry.policyFor(family.driverId), isNull);
          }
        }
      },
    );
  });
}
