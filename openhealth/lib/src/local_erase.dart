import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../l10n/generated/app_localizations.dart';
import 'app_localizations_extension.dart';
import 'local_erase_stub.dart' if (dart.library.io) 'local_erase_io.dart';

export 'local_erase_stub.dart'
    if (dart.library.io) 'local_erase_io.dart'
    show finishPendingLocalErase;

class LocalEraseIncomplete implements Exception {
  const LocalEraseIncomplete();
}

/// Keep this action separate from cache cleanup, disconnect and unpair.
class LocalEraseTile extends StatelessWidget {
  const LocalEraseTile({
    super.key,
    required this.allowed,
    required this.exportBusy,
    this.request = requestLocalErase,
    this.onAccepted,
  });

  final bool Function() allowed;
  final bool Function() exportBusy;
  final Future<void> Function() request;
  final VoidCallback? onAccepted;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: const Icon(Icons.delete_outline),
    title: Text(context.l10n.eraseLocal),
    subtitle: Text(context.l10n.eraseRetention),
    onTap: () => showDialog<void>(
      context: context,
      builder: (context) => _EraseDialog(action: this),
    ),
  );
}

class _EraseDialog extends StatefulWidget {
  const _EraseDialog({required this.action});
  final LocalEraseTile action;

  @override
  State<_EraseDialog> createState() => _EraseDialogState();
}

class _EraseDialogState extends State<_EraseDialog> {
  bool _confirmed = false;
  bool _busy = false;
  bool _failed = false;

  Future<void> _erase() async {
    if (!_confirmed || _busy) return;
    final locale = Localizations.localeOf(context);
    final action = widget.action;
    setState(() => _busy = true);
    try {
      if (action.exportBusy() || !action.allowed()) {
        throw StateError('Transfer or export in progress');
      }
      await action.request();
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _confirmed = false;
          _failed = true;
        });
      }
      return;
    }
    // Drop all routes and the complete controller tree. Do not let a back
    // gesture resume a session or open a store while an erase is pending.
    if (action.onAccepted case final accepted?) {
      accepted();
    } else {
      runApp(_RestartRequired(locale: locale));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final android = defaultTargetPlatform == TargetPlatform.android;
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        scrollable: true,
        title: Text(l10n.eraseLocal),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.eraseScope),
            const SizedBox(height: 12),
            Text(android ? l10n.eraseAndroid : l10n.eraseApple),
            CheckboxListTile(
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              value: _confirmed,
              onChanged: _busy
                  ? null
                  : (v) => setState(() => _confirmed = v == true),
              title: Text(l10n.eraseConsent),
            ),
            if (_failed)
              Semantics(liveRegion: true, child: Text(l10n.eraseFailed)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: _confirmed && !_busy ? _erase : null,
            child: Text(l10n.eraseConfirm),
          ),
        ],
      ),
    );
  }
}

class _RestartRequired extends StatelessWidget {
  const _RestartRequired({required this.locale});
  final Locale locale;

  @override
  Widget build(BuildContext context) => MaterialApp(
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    debugShowCheckedModeBanner: false,
    darkTheme: ThemeData.dark(),
    home: Builder(
      builder: (context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(32),
              child: Text(
                context.l10n.eraseRestart,
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
