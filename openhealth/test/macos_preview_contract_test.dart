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
    expect(releaseEntitlements, contains('com.apple.security.app-sandbox'));
    expect(
      releaseEntitlements,
      contains('com.apple.security.device.bluetooth'),
    );
    expect(
      releaseEntitlements,
      isNot(contains('com.apple.security.network.client')),
    );
    expect(releaseEntitlements, isNot(contains('keychain-access-groups')));
    expect(
      releaseEntitlements,
      isNot(contains('com.apple.security.get-task-allow')),
    );
  });

  test('macOS transport cannot expose confirmed sensor transfer', () {
    final transport = _read(
      '../packages/cgm_ble_flutter/lib/src/flutter_blue_plus_transport.dart',
    );
    final app = _read('lib/main.dart');
    final documentation = _read('../docs/macos-preview.md');

    expect(
      transport,
      contains(
        'bool get supportsBondLifecycle => !kIsWeb && Platform.isAndroid',
      ),
    );
    expect(app, contains('defaultTargetPlatform == TargetPlatform.android'));
    expect(documentation, contains('does not expose bond state'));
    expect(documentation, contains('hides **Move sensor** on macOS'));
    expect(documentation, contains('one Mac and one AiDEX sensor'));
  });

  test('macOS does not expose API-key storage', () {
    final app = _read('lib/main.dart');
    final documentation = _read('../docs/macos-preview.md');

    expect(app, contains('macosSecureStorageDisabled'));
    expect(app, contains('if (!macosSecureStorageDisabled)'));
    expect(documentation, contains('Do not paste an API key'));
  });
}
