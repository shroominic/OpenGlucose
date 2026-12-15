import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';

import '../app_localizations_extension.dart';
import 'journal_controller.dart';
import 'journal_event.dart';
import 'meal_editor.dart';

bool _canCopy(HealthEvent event) {
  if (event.source != DataSource.manual ||
      JournalKind.of(event) != JournalKind.meal) {
    return false;
  }
  final meal = event.payload;
  return meal is MealPayload &&
      (meal.description?.trim().isNotEmpty == true ||
          meal.carbsGrams != null ||
          meal.caloriesKcal != null ||
          meal.proteinGrams != null ||
          meal.fatGrams != null);
}

/// Only editable fields go into the draft. Saving assigns a new identity
/// and uses the date and time the person selected for that draft.
class PreviousMealButton extends StatelessWidget {
  const PreviousMealButton({
    required this.controller,
    required this.onSelected,
    super.key,
  });

  final JournalController controller;
  final ValueChanged<MealPayload> onSelected;

  Future<void> _choose(BuildContext context) async {
    final event = await showModalBottomSheet<HealthEvent>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _MealPicker(controller: controller),
    );
    // A deletion or edit can invalidate the selection during dismissal.
    if (context.mounted &&
        controller.ready &&
        event != null &&
        controller.events.contains(event)) {
      onSelected(event.payload! as MealPayload);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      if (!controller.ready || !controller.events.any(_canCopy)) {
        return const SizedBox.shrink();
      }
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          key: const ValueKey('copyPreviousMeal'),
          onPressed: () => _choose(context),
          icon: const Icon(Icons.history_rounded, size: 20),
          label: Text(context.l10n.copyPreviousMeal),
        ),
      );
    },
  );
}

class _MealPicker extends StatefulWidget {
  const _MealPicker({required this.controller});

  final JournalController controller;

  @override
  State<_MealPicker> createState() => _MealPickerState();
}

class _MealPickerState extends State<_MealPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          0,
          24,
          MediaQuery.viewInsetsOf(context).bottom + 16,
        ),
        child: ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) {
            // The journal is newest first. Keep that order in each section.
            final favorites = <HealthEvent>[];
            final recent = <HealthEvent>[];
            if (widget.controller.ready) {
              for (final event in widget.controller.events.where(_canCopy)) {
                final meal = event.payload! as MealPayload;
                final name = meal.description?.trim() ?? '';
                if (_query.isNotEmpty &&
                    !(name.isEmpty ? l.journalMeal : name)
                        .toLowerCase()
                        .contains(_query)) {
                  continue;
                }
                final group = event.tags.contains(favoriteMealTag)
                    ? favorites
                    : recent;
                group.add(event);
              }
            }
            return CustomScrollView(
              shrinkWrap: true,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverToBoxAdapter(
                  child: Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            l.previousMeals,
                            style: theme.textTheme.titleLarge,
                          ),
                        ),
                      ),
                      const CloseButton(),
                    ],
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8, bottom: 4),
                    child: TextField(
                      key: const ValueKey('searchPreviousMeals'),
                      autocorrect: false,
                      enableSuggestions: false,
                      enableIMEPersonalizedLearning: false,
                      textInputAction: TextInputAction.search,
                      onChanged: (text) => setState(
                        () => _query = text.trim().toLowerCase(),
                      ),
                      decoration: InputDecoration(
                        hintText: l.searchMeals,
                        prefixIcon: const Icon(Icons.search_rounded),
                        filled: true,
                        fillColor: theme.colorScheme.surfaceContainerHigh,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                ),
                if (favorites.isEmpty && recent.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 32),
                      child: Text(
                        _query.isEmpty ? l.noMealsToCopy : l.noMatchingMeals,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                if (favorites.isNotEmpty)
                  ..._section(context, favorites, favorite: true),
                if (recent.isNotEmpty)
                  ..._section(context, recent, favorite: false),
              ],
            );
          },
        ),
      ),
    );
  }

  List<Widget> _section(
    BuildContext context,
    List<HealthEvent> entries, {
    required bool favorite,
  }) {
    final theme = Theme.of(context);
    final l = context.l10n;
    final local = MaterialLocalizations.of(context);
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 4),
          child: Row(
            children: [
              if (favorite) ...[
                const Icon(Icons.star_rounded, size: 17),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    favorite ? l.mealFavorites : l.recentMeals,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      SliverList.separated(
        itemCount: entries.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final event = entries[index];
          final at = event.timestamp.toLocal();
          final meal = event.payload! as MealPayload;
          final name = meal.description?.trim() ?? '';
          final nutrition = mealNutritionSummary(context, meal);
          return ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(name.isEmpty ? l.journalMeal : name),
            subtitle: Text(
              [
                if (nutrition.isNotEmpty) nutrition,
                '${local.formatShortDate(at)} · ${TimeOfDay.fromDateTime(at).format(context)}',
              ].join('\n'),
            ),
            trailing: const Icon(Icons.content_copy_rounded, size: 18),
            onTap: () => Navigator.pop(context, event),
          );
        },
      ),
    ];
  }
}
