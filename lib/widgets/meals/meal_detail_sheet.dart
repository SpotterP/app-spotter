import 'package:flutter/material.dart';

import '../../models/meal.dart';
import '../../utils/meal_math.dart';
import '../kit/kit.dart';
import 'calorie_balance.dart';

// Los datos de un alimento apuntado. Las comidas sin macros no inventan valores
Future<void> showMealDetail(BuildContext context, Meal meal, void Function(Meal meal) onDelete) {
  final macros = [
    if (meal.protein != null) 'Proteína: ${formatGrams(meal.protein!)} g',
    if (meal.carbs != null) 'Hidratos: ${formatGrams(meal.carbs!)} g',
    if (meal.fat != null) 'Grasa: ${formatGrams(meal.fat!)} g',
  ];

  return showKitSheet<void>(
    context,
    title: meal.food.name,
    builder: (sheet) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('${meal.grams} g, ${formatKcal(meal.calories)} kcal', style: Theme.of(sheet).textTheme.titleMedium),
        for (final line in macros) Text(line, style: Theme.of(sheet).textTheme.bodyLarge),
        const SizedBox(height: 20),
        MetalButton(label: 'Listo', onPressed: () => Navigator.of(sheet).pop()),
        const SizedBox(height: 8),
        MetalButton(
          label: 'Quitar',
          kind: MetalButtonKind.danger,
          onPressed: () {
            Navigator.of(sheet).pop();
            onDelete(meal);
          },
        ),
      ],
    ),
  );
}
