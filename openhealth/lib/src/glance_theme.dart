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
  });
  final Map<T, String> values;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.hasBoundedWidth
            ? (box.maxWidth - 6) / values.length
            : null;
        return Material(
          color: Color(dark ? 0xFF191C22 : 0xFFF1F2F4),
          borderRadius: BorderRadius.circular(15),
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: Wrap(
              children: [
                for (final entry in values.entries)
                  SizedBox(
                    width: width?.clamp(44.0, double.infinity),
                    child: Semantics(
                      selected: entry.key == selected,
                      button: true,
                      inMutuallyExclusiveGroup: true,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => onChanged(entry.key),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 140),
                          constraints: const BoxConstraints(
                            minHeight: 44,
                            minWidth: 44,
                          ),
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            color: entry.key == selected
                                ? Color(dark ? 0xFF343941 : 0xFFFFFFFF)
                                : Colors.transparent,
                          ),
                          child: Text(
                            entry.value,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: entry.key == selected
                                  ? scheme.onSurface
                                  : scheme.onSurfaceVariant,
                              fontWeight: entry.key == selected
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
