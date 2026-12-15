import 'dart:async';

import 'package:flutter/material.dart';

import '../glance_theme.dart';
import 'app_message.dart';
import 'message_controller.dart';

typedef MessageTextResolver =
    ({String title, String body}) Function(
      BuildContext context,
      AppMessage message,
    );

/// Renders the current top contextual message (if any) as a clean, dismissible
/// banner card. Designed as a thin, self-contained widget that drops into the
/// dashboard with a single line — it owns all of its own styling and listens to
/// the [MessageController] directly, so the surrounding layout stays untouched.
///
/// Shows nothing (zero-height) when there is no message, so it is safe to leave
/// permanently in the tree.
class MessageHost extends StatelessWidget {
  const MessageHost({
    super.key,
    required this.controller,
    this.padding = const EdgeInsets.fromLTRB(20, 12, 20, 0),
    this.messageTextResolver,
  });

  final MessageController controller;
  final EdgeInsetsGeometry padding;

  /// Optional localization boundary for catalog-owned messages.
  ///
  /// The host deliberately defaults to the [AppMessage] text so it remains a
  /// reusable presentation component for custom messages. The app passes a
  /// resolver for its built-in catalog, whose IDs are stable persistence keys.
  final MessageTextResolver? messageTextResolver;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final message = controller.topMessage;
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SizeTransition(
              sizeFactor: animation,
              axisAlignment: -1,
              child: child,
            ),
          ),
          child: message == null
              ? const SizedBox.shrink(key: ValueKey<String>('messageHostEmpty'))
              : Padding(
                  key: ValueKey<String>('messageHost-${message.id}'),
                  padding: padding,
                  child: _MessageCard(
                    message: message,
                    onDismiss: () => unawaited(controller.dismiss(message)),
                    messageTextResolver: messageTextResolver,
                  ),
                ),
        );
      },
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.message,
    required this.onDismiss,
    this.messageTextResolver,
  });

  final AppMessage message;
  final VoidCallback onDismiss;
  final MessageTextResolver? messageTextResolver;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final alert = message.kind == AppMessageKind.alert;
    final icon = switch (message.kind) {
      AppMessageKind.tip => Icons.lightbulb_outline_rounded,
      AppMessageKind.info => Icons.info_outline_rounded,
      AppMessageKind.alert => Icons.warning_amber_rounded,
    };
    final accent = alert ? GlanceColors.high(context) : colors.onSurface;
    final text =
        messageTextResolver?.call(context, message) ??
        (title: message.title, body: message.body);

    return DecoratedBox(
      key: ValueKey<String>('messageCard-${message.id}'),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: alert ? accent : colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(top: 1, right: 12),
              child: Icon(icon, size: 20, color: accent),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    text.title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    text.body,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            if (message.dismissible)
              IconButton(
                key: ValueKey<String>('messageDismiss-${message.id}'),
                onPressed: onDismiss,
                iconSize: 18,
                color: accent,
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                icon: const Icon(Icons.close_rounded),
              )
            else
              const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }
}
