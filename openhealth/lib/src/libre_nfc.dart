import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// This describes only the NFC tag touched during the current check.
/// No result identifies a Bluetooth peripheral or authorizes a session.
enum LibreNfcResult {
  libre2Gen1,
  unsupported,
  unavailable,
  disabled,
  cancelled,
  timedOut,
  failed,
}

/// One foreground model check. Identifiers and patch data stay on Android.
class LibreNfc {
  const LibreNfc();

  static const _channel = MethodChannel('com.openglucose.app/libre_nfc');
  static const _shortDeadline = Duration(seconds: 2);
  static int _sequence = 0;
  static int? _active;

  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Hardware presence only. A disabled adapter can still be enabled by the
  /// user and is distinguished from a missing adapter when scanning starts.
  Future<bool> isAvailable() async {
    if (!_supported) return false;
    try {
      return await _channel.invokeMethod<bool>('isAvailable') == true;
    } on Object {
      return false;
    }
  }

  /// Call only after explicit consent. One operation owns the reader.
  Future<LibreNfcResult> scan() async {
    if (!_supported || _active != null) return LibreNfcResult.unavailable;
    final id = ++_sequence;
    _active = id;
    try {
      // Native reader mode expires after 20 seconds, even if Dart goes away.
      final result = await _channel
          .invokeMethod<String>('scan', id)
          .timeout(const Duration(seconds: 22));
      if (_active != id) return LibreNfcResult.cancelled;
      return LibreNfcResult.values.where((v) => v.name == result).firstOrNull ??
          LibreNfcResult.failed;
    } on TimeoutException {
      if (_active != id) return LibreNfcResult.cancelled;
      await cancel();
      return LibreNfcResult.timedOut;
    } on MissingPluginException {
      return LibreNfcResult.unavailable;
    } on Object {
      return _active == id ? LibreNfcResult.failed : LibreNfcResult.cancelled;
    } finally {
      if (_active == id) _active = null;
    }
  }

  Future<void> cancel() async {
    final id = _active;
    if (id == null) return;
    _active = null;
    try {
      await _channel.invokeMethod<void>('cancel', id).timeout(_shortDeadline);
    } on Object {
      // Native expiry and onPause remain active without a Dart listener.
    }
  }
}
