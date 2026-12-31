import 'package:flutter/material.dart';

import '../../models/meal.dart';
import '../../utils/meal_math.dart';
import '../kit/kit.dart';
import 'grams_stepper.dart';
import 'slot_selector.dart';

// El alimento elegido del catálogo: los gramos, la comida y el botón para añadirlo
class SelectedFoodCard extends StatelessWidget {
  final Food food;
  final TextEditingController controller;
  final String mealTime;
  final ValueChanged<String> onMealTimeChanged;
  final VoidCallback onGramsChanged;
  final VoidCallback onSave;
  final bool saving;

  const SelectedFoodCard({
    super.key,
    required this.food,
    required this.controller,
    required this.mealTime,
    required this.onMealTimeChanged,
    required this.onGramsChanged,
    required this.onSave,
    required this.saving,
  });

  @override
  Widget build(BuildContext context) {
    final error = gramsError(controller.text);
    final grams = parseGrams(controller.text);
    final kcal = error == null && grams != null ? mealCalories(food.caloriesPer100g, grams) : null;

    return MetalSurface(
      metal: Metal.plain,
      padding: const EdgeInsets.all(14),
      margin: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(food.name, style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          GramsStepper(controller: controller, label: 'Gramos', errorText: error, onChanged: onGramsChanged),
          const SizedBox(height: 12),
          SlotSelector(value: mealTime, onChanged: onMealTimeChanged),
          const SizedBox(height: 12),
          MetalButton(
            label: saving ? 'Guardando…' : (kcal == null ? 'Añadir' : 'Añadir $kcal kcal'),
            kind: MetalButtonKind.gold,
            onPressed: saving || kcal == null ? null : onSave,
          ),
        ],
      ),
    );
  }
}
