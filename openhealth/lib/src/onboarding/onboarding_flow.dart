import 'dart:async';
import 'dart:math' as math;

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:openglucose/src/app_localizations_extension.dart';

import '../display_preferences.dart';
import '../experiments/experiment_preferences.dart';
import 'onboarding_store.dart';

/// Skippable first-run onboarding.
///
/// A short sequence of intro screens: welcome, how it works, a target-range
/// picker, and a "connect your sensor" handoff. On completion (or skip) it
/// persists state via [OnboardingStore] and invokes [onFinished], which the
/// launch gate uses to hand off to the existing scan/connect flow.
class OnboardingFlow extends StatefulWidget {
  const OnboardingFlow({
    super.key,
    required this.store,
    required this.onFinished,
    this.unit = GlucoseUnit.mgdl,
  });

  final OnboardingStore store;

  /// Called once onboarding is completed or skipped (after persistence).
  final VoidCallback onFinished;

  /// Display unit for the target-range step. Defaults to mg/dL.
  final GlucoseUnit unit;

  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<OnboardingFlow> {
  final PageController _pageController = PageController();

  // Target range, held in mg/dL (canonical). Picker edits in the chosen unit.
  late final _initialRangeMgdl = RangeValues(
    widget.store.targetLowMgdl,
    widget.store.targetHighMgdl,
  );
  RangeValues? _editedRangeMgdl;

  int _page = 0;
  bool _finishing = false;

  static const int _lastPage = 3;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _next() {
    if (_page >= _lastPage) {
      unawaited(_finish(targetRange: true));
      return;
    }
    unawaited(
      _pageController.nextPage(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeInOutCubic,
      ),
    );
  }

  Future<void> _finish({required bool targetRange}) async {
    if (_finishing) {
      return;
    }
    setState(() => _finishing = true);
    try {
      await widget.store.complete(
        targetLowMgdl: targetRange ? _editedRangeMgdl?.start : null,
        targetHighMgdl: targetRange ? _editedRangeMgdl?.end : null,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _finishing = false);
      final message = targetRange && _editedRangeMgdl != null
          ? context.l10n.displaySaveError
          : context.l10n.macosWelcomeSaveFailed;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
      return;
    }
    if (!mounted) {
      return;
    }
    widget.onFinished();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _TopBar(
              onSkip: _page < _lastPage && !_finishing
                  ? () => _finish(targetRange: false)
                  : null,
            ),
            Expanded(
              child: PageView(
                key: const ValueKey<String>('onboardingPageView'),
                controller: _pageController,
                onPageChanged: (value) => setState(() => _page = value),
                children: <Widget>[
                  _WelcomeStep(),
                  _HowItWorksStep(),
                  _TargetRangeStep(
                    unit: widget.unit,
                    initialRange: _initialRangeMgdl,
                    rangeMgdl: _editedRangeMgdl ?? _initialRangeMgdl,
                    onChanged: (value) =>
                        setState(() => _editedRangeMgdl = value),
                  ),
                  _ConnectStep(),
                ],
              ),
            ),
            _Footer(
              page: _page,
              pageCount: _lastPage + 1,
              finishing: _finishing,
              accent: Theme.of(context).colorScheme.primary,
              onNext: _finishing ? null : _next,
              isLast: _page == _lastPage,
            ),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({this.onSkip});

  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Row(
        children: <Widget>[
          const Spacer(),
          SizedBox(
            height: 48,
            child: onSkip == null
                ? null
                : TextButton(
                    key: const ValueKey<String>('onboardingSkipButton'),
                    onPressed: onSkip,
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(
                        context,
                      ).colorScheme.onSurfaceVariant,
                    ),
                    child: Text(context.l10n.skip),
                  ),
          ),
        ],
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({
    required this.page,
    required this.pageCount,
    required this.finishing,
    required this.accent,
    required this.onNext,
    required this.isLast,
  });

  final int page;
  final int pageCount;
  final bool finishing;
  final Color accent;
  final VoidCallback? onNext;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      child: Column(
        children: <Widget>[
          _Dots(count: pageCount, active: page, accent: accent),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const ValueKey<String>('onboardingPrimaryButton'),
              onPressed: onNext,
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                minimumSize: const Size(48, 54),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: finishing
                  ? SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Theme.of(context).colorScheme.onPrimary,
                      ),
                    )
                  : Text(
                      isLast
                          ? context.l10n.connectMySensor
                          : context.l10n.continueLabel,
                      textAlign: TextAlign.center,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({
    required this.count,
    required this.active,
    required this.accent,
  });

  final int count;
  final int active;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 280),
            margin: const EdgeInsets.symmetric(horizontal: 4),
            height: 8,
            width: i == active ? 24 : 8,
            decoration: BoxDecoration(
              color: i == active ? accent : accent.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
      ],
    );
  }
}

/// Shared scaffold for an intro step: icon medallion, title, body, optional
/// bullet rows. Keeps every screen visually consistent and light on text.
class _StepScaffold extends StatelessWidget {
  const _StepScaffold({
    required this.icon,
    required this.title,
    required this.body,
    this.bullets = const <_Bullet>[],
    this.choice,
    this.footnote,
  });

  final IconData icon;
  final String title;
  final String body;
  final List<_Bullet> bullets;
  final Widget? choice;
  final String? footnote;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(28, 12, 28, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SizedBox(height: 12),
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(icon, size: 36, color: theme.colorScheme.primary),
          ),
          const SizedBox(height: 28),
          Text(
            title,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            body,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.45,
            ),
          ),
          ?choice,
          if (bullets.isNotEmpty) ...<Widget>[
            const SizedBox(height: 24),
            for (final bullet in bullets) ...<Widget>[
              _BulletRow(bullet: bullet),
              const SizedBox(height: 16),
            ],
          ],
          if (footnote != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              footnote!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.4,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Bullet {
  const _Bullet({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;
}

class _BulletRow extends StatelessWidget {
  const _BulletRow({required this.bullet});

  final _Bullet bullet;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: Icon(bullet.icon, size: 20, color: theme.colorScheme.primary),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                bullet.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                bullet.body,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _WelcomeStep extends StatelessWidget {
  const _WelcomeStep();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return _StepScaffold(
      icon: Icons.favorite_rounded,
      title: l10n.welcomeTitle,
      body: l10n.welcomeBody,
      bullets: <_Bullet>[
        _Bullet(
          icon: Icons.lock_outline_rounded,
          title: l10n.storedLocallyTitle,
          body: l10n.storedLocallyBody,
        ),
        _Bullet(
          icon: Icons.code_rounded,
          title: l10n.openSourceTitle,
          body: l10n.openSourceBody,
        ),
      ],
      footnote: l10n.wellnessDisclaimer,
    );
  }
}

class _HowItWorksStep extends StatelessWidget {
  const _HowItWorksStep();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return _StepScaffold(
      icon: Icons.sensors_rounded,
      title: l10n.howItWorksTitle,
      body: l10n.howItWorksBody,
      bullets: <_Bullet>[
        _Bullet(
          icon: Icons.touch_app_rounded,
          title: l10n.applySensorTitle,
          body: l10n.applySensorBody,
        ),
        _Bullet(
          icon: Icons.hourglass_bottom_rounded,
          title: l10n.warmupTitle,
          body: l10n.warmupBody,
        ),
        _Bullet(
          icon: Icons.timelapse_rounded,
          title: l10n.readingEveryMinuteTitle,
          body: l10n.readingEveryMinuteBody,
        ),
      ],
    );
  }
}

class _TargetRangeStep extends StatelessWidget {
  const _TargetRangeStep({
    required this.unit,
    required this.initialRange,
    required this.rangeMgdl,
    required this.onChanged,
  });

  final GlucoseUnit unit;
  final RangeValues initialRange;
  final RangeValues rangeMgdl;
  final ValueChanged<RangeValues> onChanged;

  // Slider bounds in mg/dL; the picker snaps low/high to sensible steps.
  static const double _minMgdl = 50;
  static const double _maxMgdl = 250;
  static const double _stepMgdl = 5;

  String _format(BuildContext context, double mgdl) {
    final display = DisplayPreferences(
      unit: unit,
      targetLowMgdl: rangeMgdl.start,
      targetHighMgdl: rangeMgdl.end,
    );
    return context.localizeDecimal(
      display.formatReferenceValue(unit.convertFromMgdl(mgdl)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    // Settings accepts saved ranges beyond the first-run slider's bounds.
    final min = math.min(_minMgdl, initialRange.start);
    final max = math.max(_maxMgdl, initialRange.end);
    // A discrete slider rounds both handles, even when the user only
    // moves one. Preserve values entered with finer precision in Settings.
    final onGrid =
        min == _minMgdl &&
        max == _maxMgdl &&
        initialRange.start % _stepMgdl == 0 &&
        initialRange.end % _stepMgdl == 0;
    final divisions = onGrid
        ? ((_maxMgdl - _minMgdl) / _stepMgdl).round()
        : null;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(28, 12, 28, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SizedBox(height: 12),
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(
              Icons.tune_rounded,
              size: 36,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 28),
          Text(
            l10n.targetRangeTitle,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            l10n.targetRangeBody,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 28),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: theme.colorScheme.outlineVariant),
            ),
            child: Column(
              children: <Widget>[
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: <Widget>[
                      Text(
                        _format(context, rangeMgdl.start),
                        key: const ValueKey<String>('onboardingRangeLow'),
                        style: theme.textTheme.displaySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          '–',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      Text(
                        _format(context, rangeMgdl.end),
                        key: const ValueKey<String>('onboardingRangeHigh'),
                        style: theme.textTheme.displaySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          unit.label,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                RangeSlider(
                  key: const ValueKey<String>('onboardingRangeSlider'),
                  semanticFormatterCallback: (value) =>
                      '${_format(context, value)} ${unit.label}',
                  values: rangeMgdl,
                  min: min,
                  max: max,
                  divisions: divisions,
                  activeColor: theme.colorScheme.primary,
                  inactiveColor: theme.colorScheme.primary.withValues(
                    alpha: 0.18,
                  ),
                  labels: RangeLabels(
                    _format(context, rangeMgdl.start),
                    _format(context, rangeMgdl.end),
                  ),
                  onChanged: (values) {
                    // Keep a minimum gap between handles.
                    if (values.end - values.start < _stepMgdl) {
                      return;
                    }
                    onChanged(values);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            l10n.targetRangeHint,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _ConnectStep extends StatelessWidget {
  const _ConnectStep();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return _StepScaffold(
      icon: Icons.bluetooth_searching_rounded,
      title: l10n.readyTitle,
      body: l10n.readyBody,
      choice: const ExperimentSwitch(),
      bullets: <_Bullet>[
        _Bullet(
          icon: Icons.bluetooth_rounded,
          title: l10n.turnOnBluetoothTitle,
          body: l10n.turnOnBluetoothBody,
        ),
        _Bullet(
          icon: Icons.show_chart_rounded,
          title: l10n.watchItComeAliveTitle,
          body: l10n.watchItComeAliveBody,
        ),
      ],
    );
  }
}
