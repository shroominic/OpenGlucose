import 'package:flutter/material.dart';

import 'app_localizations_extension.dart';

enum GlanceLayout {
  phone,
  rail,
  sidebar
  ;

  static GlanceLayout forSize(BuildContext context, Size window) {
    final platform = Theme.of(context).platform;
    final desktop = switch (platform) {
      TargetPlatform.macOS ||
      TargetPlatform.windows ||
      TargetPlatform.linux => true,
      _ => false,
    };
    // An iPad in Split View can have a phone-width window. Its display
    // still identifies it as a tablet, even on the 744-point iPad mini.
    final display = View.of(context).display;
    final iPad =
        platform == TargetPlatform.iOS &&
        display.size.shortestSide / display.devicePixelRatio >= 700;
    if (!desktop && !iPad && window.shortestSide < 600) return phone;
    return window.width >= 720 &&
            MediaQuery.textScalerOf(context).scale(14) <= 18
        ? sidebar
        : rail;
  }
}

enum GlanceTab {
  now(Icons.monitor_heart_outlined),
  trends(Icons.bar_chart_rounded),
  log(Icons.assignment_outlined)
  ;

  const GlanceTab(this.icon);
  final IconData icon;

  String title(BuildContext context) => switch (this) {
    now => context.l10n.glanceNow,
    trends => context.l10n.glanceTrends,
    log => context.l10n.glanceLog,
  };
}

class GlanceNavigation extends StatelessWidget {
  const GlanceNavigation({
    super.key,
    required this.layout,
    required this.current,
    required this.onSelect,
    required this.onAdd,
    required this.onSettings,
  });

  final GlanceLayout layout;
  final GlanceTab current;
  final ValueChanged<GlanceTab> onSelect;

  /// Null hides the button without moving the tabs.
  final VoidCallback? onAdd;
  final VoidCallback? onSettings;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final phone = layout == GlanceLayout.phone;
    final expanded = layout == GlanceLayout.sidebar;

    Widget destination(GlanceTab tab) {
      final selected = current == tab;
      final color = selected ? colors.onSurface : colors.onSurfaceVariant;
      final title = tab.title(context);
      final icon = Icon(tab.icon, size: phone ? 25 : 21, color: color);
      final label = Text(
        title,
        style:
            (phone ? theme.textTheme.labelMedium : theme.textTheme.labelLarge)
                ?.copyWith(
                  color: color,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
      );
      final item = Semantics(
        label: layout == GlanceLayout.rail ? title : null,
        button: true,
        selected: selected,
        enabled: true,
        child: InkWell(
          key: ValueKey('glance-${tab.name}'),
          borderRadius: BorderRadius.circular(12),
          onTap: () => onSelect(tab),
          child: phone
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      icon,
                      const SizedBox(height: 4),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: FittedBox(fit: BoxFit.scaleDown, child: label),
                      ),
                    ],
                  ),
                )
              : Ink(
                  height: 48,
                  decoration: BoxDecoration(
                    color: selected ? colors.surfaceContainerHigh : null,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: expanded
                      ? Row(
                          children: [
                            const SizedBox(width: 14),
                            icon,
                            const SizedBox(width: 12),
                            Expanded(child: label),
                          ],
                        )
                      : Center(child: icon),
                ),
        ),
      );
      return layout == GlanceLayout.rail
          ? Tooltip(message: title, excludeFromSemantics: true, child: item)
          : item;
    }

    final button = expanded
        ? FilledButton.icon(
            key: const ValueKey('glance-add'),
            onPressed: onAdd,
            icon: const Icon(Icons.add_rounded, size: 21),
            label: Text(l.journalAddEvent),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          )
        : IconButton.filled(
            key: const ValueKey('glance-add'),
            tooltip: l.journalAddEvent,
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            icon: const Icon(Icons.add_rounded, size: 27),
            onPressed: onAdd,
          );
    // Keeps the layout still, but hides the button from touch and screen readers.
    final add = Visibility(
      visible: onAdd != null,
      maintainSize: true,
      maintainAnimation: true,
      maintainState: true,
      child: button,
    );
    if (phone) {
      return Padding(
        key: const ValueKey('glance-bottom-navigation'),
        padding: const EdgeInsets.fromLTRB(6, 4, 22, 6),
        child: Row(
          children: [
            for (final tab in GlanceTab.values)
              Expanded(child: destination(tab)),
            const SizedBox(width: 12),
            add,
          ],
        ),
      );
    }

    final inset = expanded ? 12.0 : 8.0;
    return SizedBox(
      key: const ValueKey('glance-sidebar'),
      width: expanded ? 202 : 64,
      child: Material(
        color: colors.surfaceContainerLow,
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            primary: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: Padding(
                padding: EdgeInsets.fromLTRB(inset, 20, inset, 12),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (expanded) const SizedBox(width: 10),
                            ExcludeSemantics(
                              excluding: expanded,
                              child: const GlanceMark(),
                            ),
                            if (expanded) ...[
                              const SizedBox(width: 10),
                              Expanded(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: AlignmentDirectional.centerStart,
                                  child: Text(
                                    l.appTitle,
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 28),
                        for (final tab in GlanceTab.values) ...[
                          destination(tab),
                          const SizedBox(height: 4),
                        ],
                        const SizedBox(height: 12),
                        add,
                        const SizedBox(height: 12),
                      ],
                    ),
                    if (onSettings != null)
                      Tooltip(
                        message: l.settings,
                        excludeFromSemantics: true,
                        child: TextButton(
                          onPressed: onSettings,
                          style: TextButton.styleFrom(
                            foregroundColor: colors.onSurfaceVariant,
                            padding: EdgeInsets.symmetric(
                              horizontal: expanded ? 14 : 0,
                            ),
                            minimumSize: const Size.square(48),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.settings_outlined,
                                size: 21,
                                semanticLabel: expanded ? null : l.settings,
                              ),
                              if (expanded) ...[
                                const SizedBox(width: 12),
                                Expanded(child: Text(l.settings)),
                              ],
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The square is inset at three quarters of the original circular mark.
class GlanceMark extends StatelessWidget {
  const GlanceMark({super.key});
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      image: true,
      label: context.l10n.appTitle,
      child: Container(
        height: 32,
        width: 32,
        alignment: const Alignment(.65, 0),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: colors.primary,
        ),
        child: Container(
          height: 7,
          width: 7,
          decoration: BoxDecoration(
            color: colors.onPrimary,
            borderRadius: BorderRadius.circular(1.3),
          ),
        ),
      ),
    );
  }
}
