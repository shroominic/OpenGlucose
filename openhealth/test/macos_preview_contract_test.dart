import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

void main() {
  test('Mac uses the OpenGlucose mark with the system icon mask', () {
    const path = 'macos/Runner/AppIcon.icon';
    final icon = jsonDecode(_read('$path/icon.json')) as Map<String, dynamic>;
    final project = _read('macos/Runner.xcodeproj/project.pbxproj');
    expect(project, contains('AppIcon.icon in Resources'));
    expect(project, contains('folder.iconcomposer.icon'));
    expect(icon['fill'], contains('solid'));
    final group =
        (icon['groups'] as List<dynamic>).single as Map<String, dynamic>;
    final layer =
        (group['layers'] as List<dynamic>).single as Map<String, dynamic>;
    expect(layer['image-name'], 'Logo.png');
    expect(File('$path/Assets/Logo.png').lengthSync(), greaterThan(0));
  });

  test('macOS keeps its sandbox when upgrading to OpenGlucose', () {
    final info = _read('macos/Runner/Info.plist');
    final podfile = _read('macos/Podfile');
    final appInfo = _read('macos/Runner/Configs/AppInfo.xcconfig');
    final releaseConfig = _read('macos/Runner/Configs/Release.xcconfig');
    final releaseEntitlements = _read('macos/Runner/Release.entitlements');

    expect(info, contains('NSBluetoothAlwaysUsageDescription'));
    expect(podfile, contains("platform :osx, '11.0'"));
    expect(
      appInfo,
      contains('PRODUCT_BUNDLE_IDENTIFIER = com.openglucose.app.macos.preview'),
    );
    expect(appInfo.split('\n'), contains('PRODUCT_NAME = OpenGlucose'));
    expect(releaseConfig, contains('CODE_SIGN_INJECT_BASE_ENTITLEMENTS = NO'));
    expect(releaseConfig, contains('ARCHS = arm64'));
    final keys = RegExp('<key>([^<]+)</key>').allMatches(releaseEntitlements);
    expect(
      keys.map((match) => match[1]),
      unorderedEquals([
        'com.apple.security.app-sandbox',
        'com.apple.security.device.bluetooth',
        'com.apple.security.device.camera',
        'com.apple.security.network.client',
      ]),
    );
    for (final key in keys) {
      expect(
        releaseEntitlements.substring(key.end).trimLeft(),
        startsWith('<true/>'),
      );
    }
  });

  test('Mac can request sensor release but cannot remove a system bond', () {
    final transport = _read(
      '../packages/cgm_ble_flutter/lib/src/flutter_blue_plus_transport.dart',
    );
    final handoff = _read('lib/src/sensor_handoff.dart');
    final documentation = _read('../docs/macos-preview.md');

    expect(
      transport,
      contains(
        'bool get supportsBondLifecycle => !kIsWeb && Platform.isAndroid',
      ),
    );
    expect(transport, contains('bool get supportsSensorBondRelease'));
    expect(transport, contains('Platform.isIOS || Platform.isMacOS'));
    expect(handoff, contains('plan.requiresManualCleanup != _appleHost'));
    expect(handoff, contains('l.unpairAppleCleanup'));
    expect(documentation, contains('does not expose bond state'));
    expect(documentation, contains('**Unpair sensor**'));
    expect(documentation, contains('one Mac and one AiDEX sensor'));
  });

  test(
    'Mac temporary API-key warning is available in all supported languages',
    () {
      final pane = _read('lib/src/ai/ai_settings_pane.dart');
      expect(pane, contains('l10n.aiSessionWarning'));
      for (final locale in ['en', 'zh', 'es', 'de', 'fr']) {
        final catalog =
            jsonDecode(_read('lib/l10n/app_$locale.arb'))
                as Map<String, dynamic>;
        expect((catalog['aiSessionWarning'] as String).trim(), isNotEmpty);
      }
    },
  );
}
