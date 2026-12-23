import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fasting.dart';

/// Holds only the chosen schedule. Fasts are recalculated and never stored.
class FastingController extends ValueNotifier<FastingPlan> {
  FastingController(this._store)
    : super(FastingPlan.decode(_store.get(storageKey))) {
    _saved = value;
  }

  static const storageKey = 'openHealth.fasting.v1';
  final SharedPreferences _store;
  late FastingPlan _saved;
  Future<void> _pending = Future<void>.value();
  bool _closed = false;

  /// Writes stay in tap order. A failed write restores the last saved plan
  /// unless the user has already chosen another one.
  Future<bool> save(FastingPlan next) {
    value = next;
    final result = _pending.then((_) async {
      try {
        if (await _store.setString(storageKey, next.encode())) {
          _saved = next;
          return true;
        }
      } catch (_) {
        // The UI reports a generic error, never exception details.
      }
      if (!_closed && identical(value, next)) value = _saved;
      return false;
    });
    _pending = result.then((_) {});
    return result;
  }

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }
}

class FastingScope extends InheritedNotifier<FastingController> {
  const FastingScope({
    super.key,
    required FastingController controller,
    required super.child,
  }) : super(notifier: controller);

  static FastingController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FastingScope>()?.notifier;
}
