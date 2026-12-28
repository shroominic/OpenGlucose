import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_localizations_extension.dart';
import 'glance_settings.dart';

const _channel = OptionalMethodChannel('openglucose/github_updates');
const _lastCheck = 'openGlucose.apk.lastCheck';
const _dismissed = 'openGlucose.apk.dismissed';
const _automatic = 'openGlucose.apk.automatic';

Future<bool> _supported() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
  try {
    return await _channel.invokeMethod<bool>('available') == true;
  } on PlatformException {
    return false;
  }
}

typedef _Offer = ({String version, int mb, bool permission});

// A slow launch check and a manual check share the same native offer.
Future<_Offer?>? _checking;
Future<_Offer?> _check() => _checking ??= _fetch().whenComplete(() {
  _checking = null;
});

Future<_Offer?> _fetch() async {
  final data = await _channel.invokeMapMethod<String, Object?>('check');
  if (data == null) return null;
  return (
    version: data['version']! as String,
    mb: ((data['size']! as int) / 1000000).ceil(),
    permission: data['permission']! as bool,
  );
}

/// Mounted after onboarding. Never overlay setup, a sheet, or a background app.
class AndroidUpdatePrompt extends StatefulWidget {
  const AndroidUpdatePrompt({
    required this.child,
    required this.preferences,
    super.key,
  });

  final Widget child;
  final SharedPreferences preferences;

  @override
  State<AndroidUpdatePrompt> createState() => _AndroidUpdatePromptState();
}

class _AndroidUpdatePromptState extends State<AndroidUpdatePrompt> {
  late final AppLifecycleListener _lifecycle;
  bool _busy = false;
  bool get _visible =>
      mounted &&
      ModalRoute.of(context)?.isCurrent == true &&
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _resume);
    WidgetsBinding.instance.addPostFrameCallback((_) => _resume());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _resume() async {
    if (!_visible || _busy) return;
    final prefs = widget.preferences;
    if (prefs.getBool(_automatic) == false) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final elapsed = now - (prefs.getInt(_lastCheck) ?? 0);
    if (elapsed >= 0 && elapsed < Duration.millisecondsPerDay) return;
    _busy = true;
    try {
      if (!await _supported() || !_visible) return;
      await prefs.setInt(_lastCheck, now);
      final offer = await _check();
      if (offer == null ||
          !_visible ||
          prefs.getBool(_automatic) == false ||
          prefs.getString(_dismissed) == offer.version) {
        return;
      }
      if (!mounted) return;
      await _showUpdate(context, prefs, offer: offer);
    } on Object {
      // An offline check never blocks the dashboard or displays a failure.
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class AndroidUpdateRow extends StatefulWidget {
  const AndroidUpdateRow({super.key});

  @override
  State<AndroidUpdateRow> createState() => _AndroidUpdateRowState();
}

class _AndroidUpdateRowState extends State<AndroidUpdateRow> {
  late final Future<bool> _available = _supported();

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: _available,
    builder: (context, result) => result.data == true
        ? GlanceSettingsRow(
            icon: Icons.system_update_rounded,
            title: context.l10n.apkCheck,
            onTap: () async {
              final prefs = await SharedPreferences.getInstance();
              if (context.mounted) await _showUpdate(context, prefs);
            },
          )
        : const SizedBox.shrink(),
  );
}

Future<void> _showUpdate(
  BuildContext context,
  SharedPreferences prefs, {
  _Offer? offer,
}) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _UpdateDialog(prefs: prefs, offer: offer),
  );
}

class _UpdateDialog extends StatefulWidget {
  const _UpdateDialog({required this.prefs, this.offer});
  final SharedPreferences prefs;
  final _Offer? offer;

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

enum _Phase { checking, current, ready, downloading, denied, failed }

class _UpdateDialogState extends State<_UpdateDialog> {
  late _Offer? _offer = widget.offer;
  _Phase _phase = _Phase.checking;
  int _percent = 0;

  @override
  void initState() {
    super.initState();
    if (_offer == null) {
      unawaited(_refresh());
    } else {
      _phase = _Phase.ready;
    }
  }

  void _cancelDownload() {
    if (_phase == _Phase.downloading) {
      _phase = _Phase.ready;
      unawaited(
        _channel.invokeMethod<void>('cancel').catchError((Object _) {}),
      );
    }
  }

  @override
  void dispose() {
    _channel.setMethodCallHandler(null);
    _cancelDownload();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() => _phase = _Phase.checking);
    try {
      final offer = await _check();
      if (!mounted) return;
      setState(() {
        _offer = offer;
        _phase = offer == null ? _Phase.current : _Phase.ready;
      });
    } on Object {
      if (mounted) setState(() => _phase = _Phase.failed);
    }
  }

  Future<void> _install() async {
    setState(() {
      _percent = 0;
      _phase = _Phase.downloading;
    });
    _channel.setMethodCallHandler((call) async {
      if (mounted && call.method == 'progress') {
        setState(() => _percent = call.arguments as int);
      }
    });
    try {
      final result = await _channel.invokeMethod<String>(
        'install',
        _offer!.version,
      );
      if (!mounted) return;
      setState(() {
        _phase = switch (result) {
          'denied' => _Phase.denied,
          'cancelled' => _Phase.ready,
          'installed' => _Phase.current,
          _ => _Phase.failed,
        };
      });
    } on Object {
      if (mounted) setState(() => _phase = _Phase.failed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final offer = _offer;
    final manual = widget.offer == null;
    final downloading = _phase == _Phase.downloading;
    final ready = _phase == _Phase.ready || _phase == _Phase.denied;
    return PopScope(
      onPopInvokedWithResult: (popped, _) {
        if (popped) _cancelDownload();
      },
      child: AlertDialog(
        scrollable: true,
        icon: const Icon(Icons.system_update_rounded),
        title: Text(
          offer == null ? l.apkCheck : 'OpenGlucose ${offer.version}',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            switch (_phase) {
              _Phase.checking => const LinearProgressIndicator(),
              _Phase.current => Text(l.apkCurrent),
              _Phase.ready => Text(l.apkOffer(offer!.mb)),
              _Phase.denied => Text(l.apkDenied),
              _Phase.failed => Text(
                offer == null ? l.apkCheckFailed : l.apkFailed,
              ),
              _Phase.downloading => Column(
                children: [
                  LinearProgressIndicator(
                    value: _percent == 0 ? null : _percent / 100,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _percent == 100
                        ? l.apkVerifying
                        : l.apkDownloading(_percent),
                  ),
                ],
              ),
            },
            if (_phase == _Phase.ready && offer!.permission)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(l.apkAllow),
              ),
            if (manual && !downloading)
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text(l.apkAutomatic),
                value: widget.prefs.getBool(_automatic) ?? true,
                onChanged: (enabled) async {
                  await widget.prefs.setBool(_automatic, enabled);
                  if (mounted) setState(() {});
                },
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              if (ready && offer != null && !manual) {
                unawaited(widget.prefs.setString(_dismissed, offer.version));
              }
              Navigator.pop(context);
            },
            child: Text(
              downloading
                  ? l.cancel
                  : ready
                  ? l.apkLater
                  : l.close,
            ),
          ),
          if (ready)
            FilledButton(onPressed: _install, child: Text(l.apkUpdate)),
          if (_phase == _Phase.failed)
            FilledButton(onPressed: _refresh, child: Text(l.tryAgain)),
        ],
      ),
    );
  }
}
