import 'package:flutter/material.dart';

import '../../models/meal_estimate.dart';
import '../../theme/app_palette.dart';
import '../../utils/meal_math.dart';
import '../kit/kit.dart';
import 'grams_stepper.dart';
import 'slot_selector.dart';

// Lo que la IA ha entendido del texto, con sus gramos para corregirlos antes de guardar
class TextEstimateCard extends StatelessWidget {
  final MealEstimate estimate;
  final List<TextEditingController> controllers;
  final String mealTime;
  final ValueChanged<String> onMealTimeChanged;
  final VoidCallback onGramsChanged;
  final VoidCallback onSave;
  final bool saving;

  const TextEstimateCard({
    super.key,
    required this.estimate,
    required this.controllers,
    required this.mealTime,
    required this.onMealTimeChanged,
    required this.onGramsChanged,
    required this.onSave,
    required this.saving,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final calories = [
      for (var i = 0; i < estimate.items.length; i++)
        mealCalories(estimate.items[i].food.caloriesPer100g, parseGrams(controllers[i].text) ?? estimate.items[i].grams),
    ];
    final total = calories.fold<int>(0, (sum, kcal) => sum + kcal);

    return MetalSurface(
      metal: Metal.plain,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < estimate.items.length; i++) ...[
            Text(estimate.items[i].food.name, style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700)),
            Text('${calories[i]} kcal', style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            GramsStepper(fieldKey: Key('ai-grams-$i'), controller: controllers[i], label: 'Gramos', onChanged: onGramsChanged),
            const SizedBox(height: 12),
          ],
          Text(
            'Estimación aproximada. Referencias: USDA FoodData Central. Corrige los gramos si no cuadran.',
            style: theme.textTheme.bodySmall?.copyWith(color: context.palette.inkMuted),
          ),
          const SizedBox(height: 12),
          SlotSelector(value: mealTime, onChanged: onMealTimeChanged),
          const SizedBox(height: 12),
          MetalButton(
            label: saving ? 'Guardando…' : 'Añadir $total kcal',
            kind: MetalButtonKind.gold,
            onPressed: saving || estimate.items.isEmpty ? null : onSave,
          ),
        ],
      ),
    );
  }
}
