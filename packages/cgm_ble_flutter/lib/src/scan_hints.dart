import 'package:cgm_ble/cgm_ble.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart' as fbp;

// Android API 26+ reports ScanResult.isConnectable(). The Darwin adapter
// cannot distinguish an absent CoreBluetooth flag from an explicit false.
bool? advertisedConnectability(bool value, {required bool android}) =>
    android || value ? value : null;

Future<Map<String, BleLocalConnection>> lookupScanHints({
  required String platform,
  required Set<String> deviceIds,
  required List<String> withServices,
  required Future<List<fbp.BluetoothDevice>> Function() bonded,
  required Future<List<fbp.BluetoothDevice>> Function(List<fbp.Guid>) connected,
}) async {
  if (deviceIds.isEmpty) return const {};
  try {
    final List<fbp.BluetoothDevice> devices;
    final BleLocalConnection hint;
    if (platform == 'android') {
      devices = await bonded();
      hint = BleLocalConnection.paired;
    } else if ((platform == 'ios' || platform == 'macos') &&
        withServices.isNotEmpty) {
      devices = await connected(withServices.map(fbp.Guid.new).toList());
      hint = BleLocalConnection.connected;
    } else {
      return const {};
    }
    return {
      for (final device in devices)
        if (deviceIds.contains(device.remoteId.str)) device.remoteId.str: hint,
    };
  } on Object {
    // Never propagate native error text or an unrelated device identity.
    return const {};
  }
}
