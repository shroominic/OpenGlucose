import 'package:cgm_aidex/cgm_aidex.dart';
import 'package:cgm_ble/cgm_ble.dart';
import 'package:cgm_ble_flutter/cgm_ble_flutter.dart';
import 'package:cgm_core/cgm_core.dart';
import 'package:cgm_discovery/cgm_discovery.dart';
import 'package:flutter/foundation.dart';

import 'cgm_driver_registry.dart';
import 'demo_driver.dart';
import 'mock_scenarios.dart';
import 'sensor_driver_policy.dart';

/// When built with `--dart-define=OG_DEMO=true`, native/simulator builds use the
/// in-memory [DemoCgmDriver] instead of the real BLE driver, so the app can be
/// exercised in the iOS simulator (which has no Bluetooth). Defaults to false,
/// so production builds are unchanged and keep using the real Aidex driver.
const bool kOgDemo = bool.fromEnvironment('OG_DEMO', defaultValue: false);

/// Initial mock scenario for OG_DEMO builds, e.g.
/// `--dart-define=OG_SCENARIO=activeHigh`. Unknown/empty values fall back to
/// [MockScenario.activeNormal]. Ignored unless OG_DEMO is set. The scenario can
/// also be switched at runtime from the Developer settings tab.
const String kOgScenario = String.fromEnvironment('OG_SCENARIO');

/// Suppresses the BLE plugin's native DEBUG default before any BLE operation.
/// Debug/profile development behavior remains available for local diagnosis;
/// distributable release builds fail closed if suppression cannot be applied.
Future<void> configurePlatformPrivacyDefaults() async {
  if (kReleaseMode) {
    await disableFlutterBluePlusLogs();
  }
}

CgmDriver buildPlatformDriver() {
  if (kOgDemo && kReleaseMode) {
    throw UnsupportedError('OG_DEMO is disabled in release builds.');
  }
  if (kOgDemo) {
    return DemoCgmDriver(initialScenario: MockScenario.fromId(kOgScenario));
  }
  return buildNativeRegistry(const FlutterBluePlusTransport());
}

CgmDriverRegistry buildNativeRegistry(
  BleTransport transport, {
  // A table opts this entire protocol family into exact revision matching.
  // Keep the established shared implementation until the physical matrix
  // covers existing devices. Never turn test observations into an allowlist.
  CgmFirmwareRouter<AidexReadingDecoder>? aidexFirmware,
}) {
  final aidex = AidexSensorDriver(transport, firmwareRouter: aidexFirmware);
  return CgmDriverRegistry(
    transport: transport,
    betaFamilies: BetaSensorFamily.values,
    registrations: [
      CgmDriverRegistration(
        driver: aidex,
        scanServiceUuids: AidexDiscovery.scanServiceUuids,
        discover: aidex.discovery.mapScanResult,
        discoverWithoutServices: aidex.discovery.mapWithoutServices,
        policy: SensorDriverPolicy.aidex,
      ),
    ],
  );
}
