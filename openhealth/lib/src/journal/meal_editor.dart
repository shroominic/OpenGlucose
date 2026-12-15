import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';

import '../app_language_controller.dart';
import '../app_localizations_extension.dart';

enum _Nutrient {
  calories('mealCalories'),
  carbs('mealCarbs'),
  protein('mealProtein'),
  fat('mealFat')
  ;

  const _Nutrient(this.key);

  final String key;

  String get unit => this == calories ? 'kcal' : 'g';

  String label(BuildContext context) => switch (this) {
    calories => context.l10n.mealCalories,
    carbs => context.l10n.mealCarbs,
    protein => context.l10n.healthChartProtein,
    fat => context.l10n.healthChartFat,
  };

  double? amount(MealPayload? meal) => switch (this) {
    calories => meal?.caloriesKcal,
    carbs => meal?.carbsGrams,
    protein => meal?.proteinGrams,
    fat => meal?.fatGrams,
  };
}

String _amountText(AppLanguage language, double? amount) {
  if (amount == null) return '';
  final text = amount.toString();
  return language.localizeDecimal(
    text.endsWith('.0') ? text.substring(0, text.length - 2) : text,
  );
}

/// Include only quantities the person entered.
String mealNutritionSummary(BuildContext context, MealPayload meal) => [
  for (final nutrient in _Nutrient.values)
    if (nutrient.amount(meal) case final value?)
      [
        if (nutrient != _Nutrient.calories) nutrient.label(context),
        _amountText(context.appLanguage, value),
        nutrient.unit,
      ].join(' '),
].join(' · ');

/// A sheet owns one draft. Copying or cancelling never writes to the journal.
class MealDraft {
  MealDraft(this._language, MealPayload? initial, {this.favorite = false}) {
    if (initial != null) _populate(initial);
  }

  final AppLanguage _language;
  final _name = TextEditingController();
  final Map<_Nutrient, TextEditingController> _fields = {
    for (final field in _Nutrient.values) field: TextEditingController(),
  };
  bool favorite;
  MealPayload? _initial;

  void _populate(MealPayload payload) {
    _initial = payload;
    _name.text = payload.description ?? '';
    for (final field in _fields.entries) {
      field.value.text = _amountText(_language, field.key.amount(payload));
    }
  }

  void replace(MealPayload payload) {
    _populate(payload);
    favorite = false;
  }

  // Accept both decimal keyboards. Reject signs, exponents, multiple
  // separators and non-finite values. An empty amount remains unknown.
  static final _decimal = RegExp(r'^(?:[0-9]+(?:[.,][0-9]+)?|[.,][0-9]+)$');

  bool _unchanged(_Nutrient field) =>
      _fields[field]!.text == _amountText(_language, field.amount(_initial));

  double? _parsed(_Nutrient field) {
    if (_unchanged(field)) return field.amount(_initial);
    final raw = _fields[field]!.text.trim();
    if (!_decimal.hasMatch(raw)) return null;
    final value = double.tryParse(raw.replaceAll(',', '.'));
    return value != null && value.isFinite ? value : null;
  }

  bool _valid(_Nutrient field) =>
      _fields[field]!.text.trim().isEmpty || _parsed(field) != null;

  bool get valid => _Nutrient.values.every(_valid);

  MealPayload? get payload {
    if (!valid) return null;
    if (_name.text == (_initial?.description ?? '') &&
        _Nutrient.values.every(_unchanged)) {
      return _initial;
    }
    final name = _name.text.trim();
    if (name.isEmpty && _fields.values.every((c) => c.text.trim().isEmpty)) {
      return null;
    }
    return MealPayload(
      description: name.isEmpty ? null : name,
      caloriesKcal: _parsed(_Nutrient.calories),
      carbsGrams: _parsed(_Nutrient.carbs),
      proteinGrams: _parsed(_Nutrient.protein),
      fatGrams: _parsed(_Nutrient.fat),
    );
  }

  void dispose() {
    _name.dispose();
    for (final field in _fields.values) {
      field.dispose();
    }
  }
}

class MealEditorFields extends StatelessWidget {
  const MealEditorFields({
    required this.draft,
    required this.onChanged,
    super.key,
  });

  final MealDraft draft;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final favorite = draft.favorite;
    final canFavorite = favorite || draft.payload != null;
    InputDecoration decoration(String label) => InputDecoration(
      labelText: label,
      filled: true,
      fillColor: colors.surfaceContainer,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: colors.onSurface),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l.mealFieldsOptional, style: theme.textTheme.bodySmall),
        const SizedBox(height: 12),
        TextFormField(
          key: const ValueKey('mealName'),
          controller: draft._name,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.next,
          autocorrect: false,
          enableSuggestions: false,
          enableIMEPersonalizedLearning: false,
          onChanged: (_) => onChanged(),
          decoration: decoration(l.mealName).copyWith(
            suffixIcon: IconButton(
              key: const ValueKey('mealFavorite'),
              tooltip: favorite ? l.mealRemoveFavorite : l.mealAddFavorite,
              isSelected: favorite,
              icon: const Icon(Icons.star_border_rounded),
              selectedIcon: const Icon(Icons.star_rounded),
              onPressed: canFavorite
                  ? () {
                      draft.favorite = !favorite;
                      onChanged();
                    }
                  : null,
            ),
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final scale = MediaQuery.textScalerOf(context).scale(16);
            final half = (constraints.maxWidth - 12) / 2;
            final width = half >= scale * 9 ? half : constraints.maxWidth;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final nutrient in _Nutrient.values)
                  SizedBox(
                    width: width,
                    child: TextFormField(
                      key: ValueKey(nutrient.key),
                      controller: draft._fields[nutrient],
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textInputAction: nutrient == _Nutrient.fat
                          ? TextInputAction.done
                          : TextInputAction.next,
                      enableSuggestions: false,
                      enableIMEPersonalizedLearning: false,
                      autocorrect: false,
                      onChanged: (_) => onChanged(),
                      decoration: decoration(nutrient.label(context)).copyWith(
                        suffixText: nutrient.unit,
                        floatingLabelBehavior: FloatingLabelBehavior.always,
                        errorText: draft._valid(nutrient)
                            ? null
                            : l.mealInvalidAmount,
                        errorMaxLines: 4,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
