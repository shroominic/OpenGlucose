import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';

import '../app_localizations_extension.dart';
import 'journal_event.dart';

/// The filter belongs to Log. It never changes the controller's snapshot,
/// the event markers in Now, or the entries considered for overlapping meals.
class JournalEventList extends StatefulWidget {
  const JournalEventList({
    super.key,
    required this.entries,
    required this.row,
  });

  final List<HealthEvent> entries;

  /// A shorter log is quicker to read than to filter.
  @visibleForTesting
  static int filterFrom = 8;
  final Widget Function(HealthEvent event) row;

  @override
  State<JournalEventList> createState() => _JournalEventListState();
}

class _JournalEventListState extends State<JournalEventList> {
  JournalKind? _selected;
  late List<HealthEvent> _all;
  final _groups = <JournalKind, List<HealthEvent>>{};

  @override
  void initState() {
    super.initState();
    _groupEntries();
  }

  void _groupEntries() {
    _all = [];
    _groups.clear();
    for (final event in widget.entries) {
      if (event.source != DataSource.manual) continue;
      _all.add(event);
      final kind = JournalKind.of(event);
      if (kind != null) (_groups[kind] ??= []).add(event);
    }
  }

  @override
  void didUpdateWidget(JournalEventList oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The journal publishes a new immutable list only after a successful write.
    if (identical(widget.entries, oldWidget.entries)) return;
    final previous = _all;
    _groupEntries();
    if (_selected == null) return;
    final matching = _groups[_selected];
    if (matching == null || matching.length == _all.length) {
      _selected = null;
    } else if (_all.length > previous.length) {
      // A new quick-add must be visible when the user returns to Log.
      final known = previous.map((event) => event.id).toSet();
      if (_all.any(
        (e) => !known.contains(e.id) && JournalKind.of(e) != _selected,
      )) {
        _selected = null;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    if (_all.isEmpty) return Center(child: Text(l.journalEmpty));
    final events = _groups[_selected] ?? _all;
    final today = DateTime.now();
    final canFilter =
        (_selected != null || _all.length >= JournalEventList.filterFrom) &&
        _groups.values.any((group) => group.length < _all.length);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (canFilter)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
            child: _filter(context, events.length),
          ),
        Expanded(
          child: ListView.builder(
            key: ValueKey(_selected),
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            itemCount: events.length,
            itemBuilder: (context, index) {
              final event = events[index];
              final date = event.timestamp.toLocal();
              final startsDay =
                  index == 0 ||
                  !DateUtils.isSameDay(
                    date,
                    events[index - 1].timestamp.toLocal(),
                  );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (startsDay)
                    Padding(
                      padding: EdgeInsets.only(
                        top: index == 0 && canFilter ? 12 : 24,
                        bottom: 12,
                      ),
                      child: Semantics(
                        header: true,
                        child: Text(
                          DateUtils.isSameDay(date, today)
                              ? l.journalToday
                              : MaterialLocalizations.of(
                                  context,
                                ).formatMediumDate(date),
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                      ),
                    ),
                  widget.row(event),
                  const Divider(height: 1),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _filter(BuildContext context, int count) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final options = <JournalKind?>[
      null,
      ...JournalKind.values.where(_groups.containsKey),
    ];
    String label(JournalKind? kind) =>
        kind?.label(context) ?? l.journalAllEvents;
    return MenuAnchor(
      consumeOutsideTap: true,
      alignmentOffset: const Offset(0, 6),
      style: MenuStyle(
        elevation: const WidgetStatePropertyAll(3),
        shadowColor: WidgetStatePropertyAll(
          scheme.shadow.withValues(alpha: .16),
        ),
        backgroundColor: WidgetStatePropertyAll(scheme.surfaceContainerLow),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: scheme.outlineVariant),
          ),
        ),
      ),
      menuChildren: [
        for (final kind in options)
          Semantics(
            selected: _selected == kind,
            inMutuallyExclusiveGroup: true,
            child: MenuItemButton(
              key: ValueKey('journal-filter-${kind?.name ?? 'all'}'),
              style: MenuItemButton.styleFrom(minimumSize: const Size(180, 48)),
              leadingIcon: Icon(kind?.icon ?? Icons.list_rounded, size: 18),
              autofocus: kind == _selected,
              onPressed: () => setState(() => _selected = kind),
              trailingIcon: kind == _selected
                  ? const Icon(Icons.check_rounded, size: 18)
                  : const SizedBox(width: 18),
              child: Text(label(kind)),
            ),
          ),
      ],
      builder: (context, menu, _) => PopScope(
        canPop: !menu.isOpen,
        onPopInvokedWithResult: (popped, _) {
          if (!popped && menu.isOpen) menu.close();
        },
        child: Tooltip(
          message: l.journalFilter,
          child: Semantics(
            expanded: menu.isOpen,
            child: TextButton(
              key: const ValueKey('journal-filter'),
              style: TextButton.styleFrom(
                backgroundColor: _selected == null
                    ? scheme.surfaceContainer
                    : scheme.primary,
                foregroundColor: _selected == null
                    ? scheme.onSurface
                    : scheme.onPrimary,
                minimumSize: const Size(44, 44),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
              ),
              onPressed: menu.isOpen ? menu.close : menu.open,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.filter_list_rounded, size: 18),
                  const SizedBox(width: 8),
                  Flexible(child: Text('${label(_selected)} · $count')),
                  const SizedBox(width: 6),
                  const Icon(Icons.expand_more_rounded, size: 18),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
