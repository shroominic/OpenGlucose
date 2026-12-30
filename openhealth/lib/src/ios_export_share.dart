import 'package:flutter/services.dart';

/// Presents one prepared export file in the iOS share sheet or Files picker.
///
/// OpenGlucose owns this narrow bridge because `share_plus` 12.x and 13.3.0
/// configure a popover presentation on iPhones. On iOS 26 that can leave the
/// activity controller stuck and prevent later share sheets from opening.
class IosExportShare {
  const IosExportShare({
    MethodChannel channel = const MethodChannel(channelName),
  }) : _channel = channel;

  static const channelName = 'com.openglucose.app/export_share';

  final MethodChannel _channel;

  /// Keeps the prepared CSV in use until the user saves or dismisses Files.
  /// Personal copies must never fall back to the general share sheet.
  Future<void> savePersonalCsv({required String filePath}) async {
    if (filePath.trim().isEmpty || !filePath.toLowerCase().endsWith('.csv')) {
      throw ArgumentError('A prepared CSV file is required.');
    }
    final result = await _channel.invokeMethod<String>(
      'savePersonalCsv',
      <String, Object>{'filePath': filePath},
    );
    _requireFinished(result);
  }

  Future<void> shareFile({
    required String filePath,
    required String subject,
    Rect? sharePositionOrigin,
  }) async {
    if (filePath.trim().isEmpty) {
      throw ArgumentError.value(filePath, 'filePath', 'must not be empty');
    }

    final result = await _channel.invokeMethod<String>(
      'shareFile',
      <String, Object>{
        'filePath': filePath,
        'subject': subject,
        if (sharePositionOrigin case final origin?) ...<String, double>{
          'originX': origin.left,
          'originY': origin.top,
          'originWidth': origin.width,
          'originHeight': origin.height,
        },
      },
    );
    _requireFinished(result);
  }

  static void _requireFinished(String? result) {
    if (result != 'completed' && result != 'dismissed') {
      throw PlatformException(
        code: 'export_share_failed',
        message: 'The iOS export share request returned an invalid result.',
      );
    }
  }
}
