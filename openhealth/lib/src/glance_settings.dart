import 'package:flutter/material.dart';

const appBuildLabel = '0.2.0 (39)';

/// Keep controls and Back aligned even in a full-screen desktop window.
class GlanceSettingsPage extends StatelessWidget {
  const GlanceSettingsPage({
    required this.title,
    required this.child,
    this.overview = false,
    super.key,
  });

  final String title;
  final Widget child;
  final bool overview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: overview ? 1000 : 680),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 10, 20, 8),
                  child: Row(
                    children: [
                      const BackButton(),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Semantics(
                          header: true,
                          namesRoute: true,
                          child: Text(
                            title,
                            style: overview
                                ? theme.textTheme.headlineSmall
                                : theme.textTheme.titleLarge,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(child: child),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class GlanceSettingsGroup extends StatelessWidget {
  const GlanceSettingsGroup({
    required this.label,
    required this.children,
    super.key,
  });
  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6, left: 6),
          child: Semantics(
            header: true,
            child: Text(
              label,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const Divider(height: 1, indent: 44),
          children[i],
        ],
      ],
    );
  }
}

/// The current value sits at the trailing edge or below the name if the
/// translation or the user's font size needs more room.
class GlanceSettingsRow extends StatelessWidget {
  const GlanceSettingsRow({
    required this.icon,
    required this.title,
    required this.onTap,
    this.value,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final name = Text(title, style: theme.textTheme.bodyLarge);
    final detail = value == null
        ? null
        : Text(
            value!,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          );
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: onTap != null,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
            child: Row(
              children: [
                Icon(icon, size: 22, color: colors.onSurface),
                const SizedBox(width: 16),
                Expanded(
                  child: OverflowBar(
                    spacing: 12,
                    overflowSpacing: 3,
                    alignment: MainAxisAlignment.spaceBetween,
                    overflowAlignment: OverflowBarAlignment.start,
                    children: [name, ?detail],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: colors.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
