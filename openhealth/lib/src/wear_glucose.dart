import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_controller.dart';
import 'display_preferences.dart';
import 'health_chart.dart';
import 'live_activity_payload.dart';

enum WearGlucoseStatus { waiting, sent, unavailable, failed, disableFailed }

/// A separate opt-in, independent of notification and Health Connect access.
/// Only a live, confirmed dashboard reading can reach a watch.
class WearGlucoseController extends ChangeNotifier with WidgetsBindingObserver {
  WearGlucoseController({
    required SharedPreferences preferences,
    required CgmAppController controller,
    required HealthChartController chart,
  }) : _preferences = preferences,
       _controller = controller,
       _chart = chart;

  static const _channel = MethodChannel('openglucose/wear_glucose');
  static const _key = 'openHealth.wearGlucose.enabled';
  final SharedPreferences _preferences;
  final CgmAppController _controller;
  final HealthChartController _chart;
  late final bool supported =
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      !_controller.isMockDriver;

  bool _enabled = false;
  bool _saving = false;
  bool _disposed = false;
  int _generation = 0;
  Timer? _expiry;
  Map<String, Object>? _last;
  WearGlucoseStatus _status = WearGlucoseStatus.waiting;

  bool get enabled => _enabled;
  bool get saving => _saving;
  WearGlucoseStatus get status => _status;

  void initialize() {
    if (!supported) return;
    _enabled = _preferences.get(_key) == true;
    _controller.addListener(_refresh);
    _chart.addListener(_refresh);
    WidgetsBinding.instance.addObserver(this);
    if (_enabled) retry();
  }

  Future<void> setEnabled({required bool value}) async {
    if (_saving || _disposed || !supported) return;
    if (_status == WearGlucoseStatus.disableFailed
        ? value
        : value == _enabled) {
      return;
    }
    _saving = true;
    if (!value) {
      _enabled = false;
      unawaited(_send(force: true));
    }
    notifyListeners();
    try {
      if (!await _preferences.setBool(_key, value)) {
        throw StateError('Watch setting not saved');
      }
      if (_disposed) return;
      _enabled = value;
      _status = WearGlucoseStatus.waiting;
      if (value) retry();
    } catch (_) {
      _enabled = false;
      // SharedPreferences changes its cache before the durable write. A
      // cached false does not prove that sharing will stay off on restart.
      var removed = false;
      try {
        removed = await _preferences.remove(_key);
      } catch (_) {
        // Keep the phone silent and allow retrying withdrawal in place.
      }
      _status = !removed
          ? WearGlucoseStatus.disableFailed
          : value
          ? WearGlucoseStatus.failed
          : WearGlucoseStatus.waiting;
    } finally {
      _saving = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) retry();
  }

  void retry() {
    if (_enabled) unawaited(_send(force: true));
  }

  void _refresh() {
    if (_enabled) unawaited(_send());
  }

  Map<String, Object>? _payload() {
    if (!_enabled || !_chart.readsAllowed) return null;
    final reading = _controller.dashboardReading;
    final snapshot = _controller.snapshot;
    if (reading == null || snapshot == null) return null;
    final preferences = _controller.displayPreferences;
    final now = DateTime.now();
    final until = currentReadingDeadline(
      snapshot: snapshot,
      reading: reading,
      preferences: preferences,
      now: now,
    );
    if (until == null) return null;
    final trend = currentGlucoseTrend(
      snapshot: snapshot,
      history: snapshot.history,
      latest: reading,
      preferences: preferences,
      now: now,
    );
    return {
      'value': preferences.formatDisplayValue(
        reading.displayValue(preferences),
      ),
      'unit': preferences.unit.label,
      'recordedAtMs': reading.recordedAt!.millisecondsSinceEpoch,
      'validUntilMs': until.millisecondsSinceEpoch,
      'trend': trend.symbol,
    };
  }

  // Clear immediately on withdrawal, including during an earlier delivery.
  // The native channel cancels superseded requests in invocation order.
  Future<void> _send({bool force = false}) async {
    if (_disposed) return;
    final payload = _payload();
    if (!force && mapEquals(_last, payload)) return;
    final generation = ++_generation;
    _last = payload;
    _expiry?.cancel();
    if (payload != null) {
      final until = DateTime.fromMillisecondsSinceEpoch(
        payload['validUntilMs']! as int,
      );
      _expiry = Timer(until.difference(DateTime.now()), _refresh);
    }
    var sent = false;
    try {
      sent =
          await _channel.invokeMethod<bool>(
            payload == null ? 'clear' : 'update',
            payload,
          ) ==
          true;
    } catch (_) {
      // Never log platform messages or payloads.
    }
    if (_disposed || !_enabled || generation != _generation) return;
    _status = payload == null
        ? WearGlucoseStatus.waiting
        : sent
        ? WearGlucoseStatus.sent
        : WearGlucoseStatus.unavailable;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _expiry?.cancel();
    _last = null;
    if (supported) {
      _controller.removeListener(_refresh);
      _chart.removeListener(_refresh);
      WidgetsBinding.instance.removeObserver(this);
    }
    super.dispose();
  }
}

class WearGlucoseScope extends InheritedNotifier<WearGlucoseController> {
  const WearGlucoseScope({
    super.key,
    required WearGlucoseController controller,
    required super.child,
  }) : super(notifier: controller);

  static WearGlucoseController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WearGlucoseScope>()?.notifier;
}
