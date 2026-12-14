import 'dart:async';

/// Queue the radio stop before any future scanner can start. A stuck
/// subscription must neither prevent that stop nor block the other listener.
Future<void> releaseScanResources({
  required Future<void> Function()? stop,
  required Future<void> Function()? cancelResults,
  Future<void> Function()? cancelScanning,
  Duration timeout = const Duration(seconds: 1),
}) async {
  await Future.wait<void>([
    if (stop != null) Future<void>.sync(stop),
    if (cancelResults != null) Future<void>.sync(cancelResults),
    if (cancelScanning != null) Future<void>.sync(cancelScanning),
  ], eagerError: true).timeout(timeout);
}
