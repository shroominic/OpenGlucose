import 'package:cgm_discovery/cgm_discovery.dart';
import 'package:flutter/material.dart';

import 'app_localizations_extension.dart';
import 'glance_theme.dart';

/// Offline guide to this build. Searching never starts a scan or a session.
class SensorCompatibilityPane extends StatefulWidget {
  const SensorCompatibilityPane({required this.sample, super.key});

  final bool sample;

  @override
  State<SensorCompatibilityPane> createState() =>
      _SensorCompatibilityPaneState();
}

class _SensorCompatibilityPaneState extends State<SensorCompatibilityPane> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final terms = _search.text.trim().toLowerCase().split(RegExp(r'\s+'));
    bool matches(String names) => terms.every(names.toLowerCase().contains);
    final live = ['AiDEX', 'LinX'].where(matches).toList();
    final checks = <String>[];
    final discovery = <String>[];
    for (final family in BetaSensorFamily.values) {
      final label = switch (family) {
        BetaSensorFamily.sibionics => '${family.displayName}  GS1 / GS3',
        BetaSensorFamily.anytime => '${family.displayName}  5P',
        BetaSensorFamily.libre => family.displayName,
      };
      // Search related names without implying that a scan proves the model.
      final aliases = switch (family) {
        BetaSensorFamily.sibionics => 'CBio',
        BetaSensorFamily.anytime => 'CT5',
        BetaSensorFamily.libre => 'Abbott Libre 2',
      };
      if (matches('$label $aliases')) {
        (family.canCheck ? checks : discovery).add(label);
      }
    }
    final empty = live.isEmpty && checks.isEmpty && discovery.isEmpty;
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: l.sensorGuideSearch,
              hintMaxLines: 3,
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: MaterialLocalizations.of(
                        context,
                      ).clearButtonTooltip,
                      onPressed: () => setState(_search.clear),
                      icon: const Icon(Icons.close_rounded),
                    ),
            ),
          ),
          if (widget.sample) ...[
            const SizedBox(height: 16),
            Text(l.sensorGuideSample, style: theme.textTheme.bodyMedium),
          ],
          if (empty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Semantics(
                liveRegion: true,
                child: Text(l.sensorGuideEmpty),
              ),
            ),
          if (live.isNotEmpty)
            _GuideSection(
              icon: Icons.show_chart_rounded,
              color: GlanceColors.good(context),
              title: l.sensorGuideLive,
              names: [live.join('  ·  ')],
              description: l.sensorGuideLiveDetails,
            ),
          if (checks.isNotEmpty)
            _GuideSection(
              icon: Icons.bluetooth_searching_rounded,
              color: GlanceColors.sleep(context),
              title: '${l.betaLabel} · ${l.sensorGuideCheck}',
              names: checks,
              description: l.sensorGuideCheckDetails,
            ),
          if (discovery.isNotEmpty)
            _GuideSection(
              icon: Icons.radar_rounded,
              color: muted,
              title: '${l.betaLabel} · ${l.sensorGuideDiscovery}',
              names: discovery,
              description: l.sensorGuideDiscoveryDetails,
            ),
          const Divider(height: 36),
          Semantics(
            header: true,
            child: Text(
              l.sensorGuidePlatforms,
              style: theme.textTheme.titleMedium,
            ),
          ),
          for (final detail in [
            l.sensorGuideRequirements,
            l.sensorGuideVariants,
          ])
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                detail,
                style: theme.textTheme.bodyMedium?.copyWith(color: muted),
              ),
            ),
        ],
      ),
    );
  }
}

class _GuideSection extends StatelessWidget {
  const _GuideSection({
    required this.icon,
    required this.color,
    required this.title,
    required this.names,
    required this.description,
  });

  final IconData icon;
  final Color color;
  final String title;
  final List<String> names;
  final String description;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Row(
              children: [
                Icon(icon, color: color, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.labelLarge?.copyWith(color: color),
                  ),
                ),
              ],
            ),
          ),
          for (final name in names)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(name, style: theme.textTheme.titleMedium),
            ),
          const SizedBox(height: 4),
          Text(
            description,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
