import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_controller.dart';
import 'app_localizations_extension.dart';
import 'glance_theme.dart';
import 'libre_nfc.dart';
import 'sensor_label.dart';

const _camera = MethodChannel('com.openglucose.app/sensor_qr');
const _nfc = LibreNfc();

enum _Input { camera, photo, serial }

/// Optional paths are independent of the manual Bluetooth selection flow.
class SensorSetupTools extends StatefulWidget {
  const SensorSetupTools({required this.controller, super.key});
  final CgmAppController controller;

  @override
  State<SensorSetupTools> createState() => _SensorSetupToolsState();
}

class _SensorSetupToolsState extends State<SensorSetupTools> {
  bool _qrAvailable = false;
  bool _photoAvailable = false;
  bool _nfcAvailable = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) return;
    // Independent checks. A missing NFC reader must not hide the camera, and
    // neither can prevent manual selection.
    unawaited(_checkCamera());
    unawaited(_checkPhotos());
    unawaited(_checkNfc());
  }

  Future<void> _checkCamera() async {
    try {
      final available = await _camera.invokeMethod<bool>('isAvailable') == true;
      if (mounted) setState(() => _qrAvailable = available);
    } on Object {
      // No camera support on this platform.
    }
  }

  Future<void> _checkNfc() async {
    final available = await _nfc.isAvailable();
    if (mounted) setState(() => _nfcAvailable = available);
  }

  Future<void> _checkPhotos() async {
    try {
      final available = await _camera.invokeMethod<bool>('canPickPhoto');
      if (mounted && available == true) setState(() => _photoAvailable = true);
    } on Object {
      // Manual entry also works when the system picker is unavailable.
    }
  }

  Future<void> _scanLabel(_Input input) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final l = context.l10n;
      final raw = await switch (input) {
        _Input.serial => showDialog<String>(
          context: context,
          builder: (_) => const _SerialEntry(),
        ),
        _Input.photo =>
          _camera
              .invokeMethod<String>('pickPhoto')
              .timeout(const Duration(minutes: 2)),
        _Input.camera =>
          _camera
              .invokeMethod<String>('scan', {
                'title': l.sensorQrScan,
                'hint': l.sensorQrHint,
                'cancel': l.cancel,
              })
              .timeout(const Duration(minutes: 2)),
      };
      if (!mounted ||
          raw == null ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      final label = SensorLabel.parse(raw);
      if (label == null) {
        _message(l.sensorQrUnsupported);
        return;
      }
      final controller = widget.controller;
      if (!controller.canStartPackageScan) {
        _message(l.sensorScanExpired);
        return;
      }
      // The scan view may rebuild while Bluetooth starts. The dialog owns
      // the match and receipt, so a list reorder cannot change the target.
      await showDialog<void>(
        context: context,
        builder: (_) => _PackageMatch(controller: controller, label: label),
      );
    } on PlatformException catch (error) {
      if (!mounted || error.code == 'cancelled') return;
      _message(
        input == _Input.photo
            ? context.l10n.sensorPhotoFailed
            : error.code == 'denied'
            ? context.l10n.sensorQrDenied
            : context.l10n.sensorQrFailed,
      );
    } on Object {
      if (mounted) {
        _message(
          input == _Input.photo
              ? context.l10n.sensorPhotoFailed
              : context.l10n.sensorQrFailed,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  void dispose() {
    if (_busy) {
      unawaited(_camera.invokeMethod<void>('cancel').catchError((Object _) {}));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final controller = widget.controller;
    final available = !_busy && controller.canStartPackageScan;
    if (kIsWeb) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        alignment: WrapAlignment.center,
        children: [
          if (_qrAvailable)
            OutlinedButton.icon(
              key: const ValueKey('scanSensorLabel'),
              onPressed: available ? () => _scanLabel(_Input.camera) : null,
              icon: const Icon(Icons.qr_code_scanner_rounded, size: 19),
              label: Text(l.sensorQrScan),
            ),
          if (_photoAvailable)
            OutlinedButton.icon(
              key: const ValueKey('pickSensorPhoto'),
              onPressed: available ? () => _scanLabel(_Input.photo) : null,
              icon: const Icon(Icons.photo_outlined, size: 19),
              label: Text(l.sensorPickLabel),
            ),
          TextButton.icon(
            key: const ValueKey('enterSensorSerial'),
            onPressed: available ? () => _scanLabel(_Input.serial) : null,
            icon: const Icon(Icons.keyboard_outlined, size: 19),
            label: Text(l.sensorEnterSerial),
          ),
          if (_nfcAvailable)
            OutlinedButton.icon(
              key: const ValueKey('checkLibreNfc'),
              onPressed: !available
                  ? null
                  : () => showDialog<void>(
                      context: context,
                      builder: (_) => const _LibreCheck(),
                    ),
              icon: const Icon(Icons.nfc_rounded, size: 19),
              label: Text(l.libreNfcAction),
            ),
        ],
      ),
    );
  }
}

class _SerialEntry extends StatefulWidget {
  const _SerialEntry();

  @override
  State<_SerialEntry> createState() => _SerialEntryState();
}

class _SerialEntryState extends State<_SerialEntry> {
  String _text = '';
  bool _visible = false;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        if (_visible && state != AppLifecycleState.resumed) {
          setState(() => _visible = false);
        }
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final valid = RegExp(r'^[A-Za-z0-9]{10}$').hasMatch(_text);
    void submit() {
      if (valid) Navigator.pop(context, _text);
    }

    return AlertDialog(
      scrollable: true,
      title: Text(l.sensorEnterSerial),
      content: TextField(
        autofocus: true,
        obscureText: !_visible,
        autocorrect: false,
        enableSuggestions: false,
        enableIMEPersonalizedLearning: false,
        autofillHints: null,
        textCapitalization: TextCapitalization.characters,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: l.sensorSerialHint,
          suffixIcon: IconButton(
            tooltip: _visible ? l.sensorHideSerial : l.sensorShowSerial,
            icon: Icon(
              _visible
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
            ),
            onPressed: () => setState(() => _visible = !_visible),
          ),
          errorText: !valid && _text.length >= 10 ? l.sensorSerialHint : null,
        ),
        onChanged: (text) => setState(() => _text = text.trim()),
        onSubmitted: (_) => submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.cancel),
        ),
        FilledButton(
          onPressed: valid ? submit : null,
          child: Text(l.findMySensor),
        ),
      ],
    );
  }
}

class _PackageMatch extends StatefulWidget {
  const _PackageMatch({required this.controller, required this.label});
  final CgmAppController controller;
  final SensorLabel label;

  @override
  State<_PackageMatch> createState() => _PackageMatchState();
}

class _PackageMatchState extends State<_PackageMatch>
    with WidgetsBindingObserver {
  bool _connecting = false;
  PackageMatchResult? _result;
  Timer? _expiry;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_find());
    });
  }

  Future<void> _find() async {
    final controller = widget.controller;
    if (!controller.canStartPackageScan) {
      _expire();
      return;
    }
    _expiry = Timer(const Duration(minutes: 1), _expire);
    final pending = controller.scan();
    final generation = controller.scanGeneration;
    await pending;
    if (!mounted || _result != null) return;
    if (controller.scanGeneration != generation) {
      _expire();
      return;
    }
    setState(() => _result = controller.resolvePackage(widget.label));
  }

  void _expire() {
    // Expire the search or offer, never replace unpairing guidance with a
    // prompt to retry.
    if (!mounted || _result?.failure != null) return;
    setState(() {
      _result = const PackageMatchResult.blocked(PackageMatchFailure.expired);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _expire();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _expiry?.cancel();
    super.dispose();
  }

  Future<void> _connect() async {
    final sensor = _result?.sensor;
    if (_connecting || sensor == null) return;
    _connecting = true;
    final controller = widget.controller;
    if (!identical(controller.matchPackage(widget.label), sensor)) {
      _expire();
      return;
    }
    Navigator.pop(context);
    await controller.connectScannedSensor(sensor, label: widget.label);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final match = _result?.sensor;
    final controller = widget.controller;
    final (title, message) = switch (_result?.failure) {
      PackageMatchFailure.conflict => (l.diagnosticVerify, l.sensorAmbiguous),
      PackageMatchFailure.duplicate => (
        l.diagnosticVerify,
        l.betaMultipleNearby,
      ),
      PackageMatchFailure.unpairAccepted => (
        l.reviewMove,
        l.interruptedMoveAccepted,
      ),
      PackageMatchFailure.unpairUnknown => (
        l.moveNeedsSupport,
        l.interruptedMoveUnknown,
      ),
      PackageMatchFailure.unpairReview => (
        l.reviewMove,
        l.interruptedMoveReview,
      ),
      PackageMatchFailure.scanFailed => (
        l.diagnosticScan,
        controller.scanFailureMessage ?? l.scanFailed,
      ),
      PackageMatchFailure.expired => (l.sensorScanExpired, null),
      PackageMatchFailure.missing => (l.sensorQrMissing, l.sensorQrNoMatch),
      PackageMatchFailure.unavailable => (
        l.sensorUnavailableNow,
        l.sensorQrNoMatch,
      ),
      null when match != null => (
        l.sensorQrMatched,
        '${controller.scanFamilyName(match)}  ·  ••••${controller.serialSuffix(match)}\n\n${l.sensorQrConfirm}',
      ),
      null => (l.scanning, null),
    };
    return AlertDialog(
      scrollable: true,
      constraints: const BoxConstraints(maxWidth: 430),
      icon: Icon(
        match == null ? Icons.qr_code_scanner : Icons.verified_outlined,
        color: match == null ? null : GlanceColors.good(context),
      ),
      title: Text(title),
      content: _result == null
          ? const LinearProgressIndicator()
          : message == null
          ? null
          : Text(message),
      actions: [
        TextButton(
          autofocus: true,
          onPressed: () => Navigator.pop(context),
          child: Text(_result?.failure != null ? l.close : l.cancel),
        ),
        if (match != null)
          FilledButton(
            key: const ValueKey('connectPackageMatch'),
            onPressed: _connect,
            child: Text(l.connect),
          ),
      ],
    );
  }
}

class _LibreCheck extends StatefulWidget {
  const _LibreCheck();
  @override
  State<_LibreCheck> createState() => _LibreCheckState();
}

class _LibreCheckState extends State<_LibreCheck> {
  bool _pending = false;
  LibreNfcResult? _result;

  Future<void> _start() async {
    if (_pending) return;
    setState(() => _pending = true);
    final result = await _nfc.scan();
    if (!mounted) return;
    if (result == LibreNfcResult.cancelled) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _pending = false;
      _result = result;
    });
  }

  @override
  void dispose() {
    if (_pending) unawaited(_nfc.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AlertDialog(
      scrollable: true,
      constraints: const BoxConstraints(maxWidth: 430),
      icon: const Icon(Icons.nfc_rounded),
      title: Text('${l.libreNfcAction} · ${l.betaLabel}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_pending) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 16),
          ],
          Semantics(
            liveRegion: true,
            child: Text(
              _pending
                  ? l.libreNfcHold
                  : switch (_result) {
                      LibreNfcResult.libre2Gen1 => l.libreNfcFound,
                      LibreNfcResult.disabled => l.libreNfcOff,
                      LibreNfcResult.unavailable ||
                      LibreNfcResult.unsupported => l.libreNfcUnsupported,
                      LibreNfcResult.failed ||
                      LibreNfcResult.timedOut => l.libreNfcFailed,
                      _ => l.libreNfcScope,
                    },
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          autofocus: true,
          onPressed: () => Navigator.pop(context),
          child: Text(_result == null ? l.cancel : l.close),
        ),
        if (!_pending && _result == null)
          FilledButton(onPressed: _start, child: Text(l.continueLabel)),
      ],
    );
  }
}
