import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Brand neutrals are shared across the app. Accent hues communicate state or
/// distinguish events. Each has a text or icon equivalent.
abstract final class GlanceColors {
  static Color _pair(BuildContext context, int light, int dark) =>
      Color(Theme.of(context).brightness == Brightness.dark ? dark : light);

  static Color good(BuildContext context) =>
      _pair(context, 0xFF117749, 0xFF55D59A);
  static Color high(BuildContext context) =>
      _pair(context, 0xFFA75E00, 0xFFF9B956);
  static Color low(BuildContext context) =>
      _pair(context, 0xFFC12235, 0xFFFF777C);
  static Color food(BuildContext context) =>
      _pair(context, 0xFF914523, 0xFFFFB38E);
  static Color sleep(BuildContext context) =>
      _pair(context, 0xFF265EAF, 0xFF8FBCFF);
  static Color exercise(BuildContext context) =>
      _pair(context, 0xFF7244AC, 0xFFC5A4FA);
}

ThemeData glanceTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final ink = Color(dark ? 0xFFF2F4F8 : 0xFF111A2A);
  final muted = Color(dark ? 0xFFA9B0BB : 0xFF5D6571);
  final surface = Color(dark ? 0xFF090B0F : 0xFFFFFFFF);
  final panel = Color(dark ? 0xFF15181E : 0xFFF5F6F8);
  final elevated = Color(dark ? 0xFF252930 : 0xFFE9EBEF);
  final primary = dark ? ink : Colors.black;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: ink,
        brightness: brightness,
        dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
      ).copyWith(
        primary: primary,
        onPrimary: surface,
        primaryContainer: elevated,
        onPrimaryContainer: ink,
        secondary: ink,
        onSecondary: surface,
        secondaryContainer: elevated,
        onSecondaryContainer: ink,
        surface: surface,
        onSurface: ink,
        onSurfaceVariant: muted,
        surfaceContainerLowest: surface,
        surfaceContainerLow: panel,
        surfaceContainer: panel,
        surfaceContainerHigh: elevated,
        surfaceContainerHighest: elevated,
        surfaceTint: Colors.transparent,
        outlineVariant: Color(dark ? 0xFF30353E : 0xFFE2E5EA),
      );
  final base = ThemeData(colorScheme: scheme, useMaterial3: true);
  final type = base.textTheme.apply(bodyColor: ink, displayColor: ink);
  final text = type.copyWith(
    headlineSmall: type.headlineSmall?.copyWith(
      fontSize: 26,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.8,
    ),
    titleLarge: type.titleLarge?.copyWith(
      fontSize: 21,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.45,
    ),
    titleMedium: type.titleMedium?.copyWith(
      fontSize: 17,
      fontWeight: FontWeight.w500,
      letterSpacing: -0.25,
    ),
    bodyLarge: type.bodyLarge?.copyWith(fontSize: 16, letterSpacing: -0.2),
    bodyMedium: type.bodyMedium?.copyWith(fontSize: 14, letterSpacing: -0.1),
    labelLarge: type.labelLarge?.copyWith(
      fontSize: 14,
      fontWeight: FontWeight.w500,
      letterSpacing: -0.1,
    ),
    labelMedium: type.labelMedium?.copyWith(
      fontSize: 12,
      fontWeight: FontWeight.w500,
      letterSpacing: 0,
    ),
  );
  final border = OutlineInputBorder(
    borderSide: BorderSide(color: scheme.outlineVariant),
    borderRadius: BorderRadius.circular(14),
  );
  return base.copyWith(
    textTheme: text,
    scaffoldBackgroundColor: surface,
    dividerColor: scheme.outlineVariant,
    appBarTheme: AppBarTheme(
      backgroundColor: surface,
      foregroundColor: ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: text.titleLarge,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: panel,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: panel,
      surfaceTintColor: Colors.transparent,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: panel,
      border: border,
      enabledBorder: border,
    ),
    listTileTheme: ListTileThemeData(
      iconColor: ink,
      subtitleTextStyle: text.bodyMedium?.copyWith(color: muted),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
  );
}

/// Equal-width choices with a 44-point minimum touch target. Long translated
/// labels can grow vertically instead of shrinking the user's text.
class GlanceSegments<T extends Object> extends StatelessWidget {
  const GlanceSegments({
    super.key,
    required this.values,
    required this.selected,
    required this.onChanged,
    this.overflowLabel,
    this.describe,
    this.illustration,
  });
  final Map<T, String> values;
  final T selected;
  final ValueChanged<T> onChanged;
  final Widget Function(T value)? illustration;

  /// When supplied, keep one row and put excess choices in its last segment.
  final String? overflowLabel;
  final String Function(T value)? describe;

  int _slotCount(BuildContext context, double available) {
    if ((overflowLabel == null && illustration == null) ||
        !available.isFinite) {
      return values.length;
    }
    // Lay out all short labels in one pass, in the selected weight.
    final labels = TextPainter(
      text: TextSpan(
        text: values.values.join('\n'),
        style: Theme.of(context).textTheme.labelLarge!.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    if (overflowLabel == null) {
      // Keep illustrated choices readable when a single word would wrap.
      final fits = available / values.length >= labels.width.ceil() + 12;
      labels.dispose();
      return fits ? values.length : 1;
    }
    final minimum = math.max(44, labels.width.ceil() + 2);
    var slots = (available ~/ minimum).clamp(1, values.length);
    if (slots < values.length) {
      // Leave room for the chevron on a selected menu option, even at
      // accessibility text sizes. Never shrink the user's text.
      final index = values.keys.toList().indexOf(selected);
      if (index >= slots - 1) {
        final selectedWidth = labels.computeLineMetrics()[index].width;
        slots = (available ~/ (selectedWidth + 18)).clamp(1, slots);
      }
    }
    labels.dispose();
    return slots;
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return LayoutBuilder(
      builder: (context, box) {
        final available = math.max<double>(0, box.maxWidth - 6);
        final slots = _slotCount(context, available);
        final width = box.hasBoundedWidth
            ? math.max<double>(44, available / slots)
            : null;
        final stacked = overflowLabel == null && slots < values.length;
        final visible = stacked || slots == values.length
            ? values.length
            : slots - 1;
        return Material(
          color: Color(dark ? 0xFF191C22 : 0xFFF1F2F4),
          borderRadius: BorderRadius.circular(15),
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: Wrap(
              children: [
                for (final entry in values.entries.take(visible))
                  SizedBox(
                    width: width,
                    child: _segment(
                      context,
                      active: entry.key == selected,
                      onTap: () => onChanged(entry.key),
                      child: _label(entry.key, entry.value, stacked: stacked),
                    ),
                  ),
                if (visible < values.length)
                  SizedBox(
                    width: width,
                    child: _menu(context, values.keys.skip(visible), available),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _label(T value, String text, {required bool stacked}) {
    final label = Text(text, semanticsLabel: describe?.call(value));
    if (illustration == null) return label;
    final icon = ExcludeSemantics(child: illustration!(value));
    if (stacked) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          spacing: 18,
          children: [
            icon,
            Flexible(child: label),
          ],
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 5,
      children: [icon, label],
    );
  }

  Widget _menu(BuildContext context, Iterable<T> options, double available) {
    final scheme = Theme.of(context).colorScheme;
    final active = options.contains(selected);
    final menuWidth = math.min(
      available,
      60 + 7 * MediaQuery.textScalerOf(context).scale(14),
    );
    String label(T value) => describe?.call(value) ?? values[value]!;
    return MenuAnchor(
      alignmentOffset: Offset(-menuWidth, 10),
      crossAxisUnconstrained: false,
      consumeOutsideTap: true,
      style: MenuStyle(
        alignment: AlignmentDirectional.bottomEnd,
        fixedSize: WidgetStatePropertyAll(Size.fromWidth(menuWidth)),
        backgroundColor: WidgetStatePropertyAll(scheme.surfaceContainerLow),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: scheme.outlineVariant),
          ),
        ),
      ),
      menuChildren: [
        for (final value in options)
          Semantics(
            selected: value == selected,
            child: MenuItemButton(
              autofocus: value == (active ? selected : options.first),
              onPressed: () => onChanged(value),
              trailingIcon: value == selected
                  ? const Icon(Icons.check_rounded, size: 18)
                  : const SizedBox(width: 18),
              child: Text(label(value)),
            ),
          ),
      ],
      builder: (context, controller, _) => PopScope(
        canPop: !controller.isOpen,
        onPopInvokedWithResult: (popped, _) {
          if (!popped && controller.isOpen) controller.close();
        },
        child: _segment(
          context,
          active: active,
          expanded: controller.isOpen,
          onTap: controller.isOpen ? controller.close : controller.open,
          child: Semantics(
            label: active
                ? '${label(selected)}, $overflowLabel'
                : overflowLabel,
            excludeSemantics: true,
            child: active
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(child: Text(values[selected]!)),
                      const Icon(Icons.expand_more, size: 16),
                    ],
                  )
                : const Icon(Icons.more_horiz_rounded, size: 20),
          ),
        ),
      ),
    );
  }

  Widget _segment(
    BuildContext context, {
    required bool active,
    required VoidCallback onTap,
    required Widget child,
    bool? expanded,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final color = active ? scheme.onSurface : scheme.onSurfaceVariant;
    return Semantics(
      selected: active,
      button: true,
      expanded: expanded,
      inMutuallyExclusiveGroup: expanded == null,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          alignment: Alignment.center,
          padding: EdgeInsets.symmetric(
            horizontal: overflowLabel == null ? 6 : 1,
            vertical: 7,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: active
                ? Color(dark ? 0xFF343941 : 0xFFFFFFFF)
                : Colors.transparent,
          ),
          child: DefaultTextStyle(
            textAlign: TextAlign.center,
            style: theme.textTheme.labelLarge!.copyWith(
              color: color,
              fontWeight: active ? FontWeight.w600 : FontWeight.w400,
            ),
            child: IconTheme.merge(
              data: IconThemeData(color: color),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
