import 'package:flutter/material.dart';

import '../models/meal.dart';

// Las cuatro franjas que enseña Comidas, en el orden del día. La API guarda la merienda como snack
const slotOrder = ['desayuno', 'comida', 'snack', 'cena'];

// El nombre de la franja tal y como lo ve el usuario
String slotLabel(String time) => time == 'snack' ? 'Merienda' : mealTimeLabel(time);

// Una franja de Comidas: su nombre, las kcal que suma, un + para apuntar en ella y sus comidas.
// Vacía, dice "Sin apuntar todavía".
class MealSlotCard extends StatelessWidget {
  final String time;
  final List<Meal> meals;
  final VoidCallback onAdd;
  final void Function(Meal meal) onDelete;

  const MealSlotCard({super.key, required this.time, required this.meals, required this.onAdd, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = slotLabel(time);
    final calories = meals.fold<int>(0, (sum, meal) => sum + meal.calories);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(label, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold))),
                Text(meals.isEmpty ? '—' : '$calories kcal', style: theme.textTheme.titleSmall),
                IconButton(onPressed: onAdd, icon: const Icon(Icons.add), tooltip: 'Apuntar en $label'),
              ],
            ),
            if (meals.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 12, bottom: 4),
                child: Text(meals.map((meal) => meal.food.name).join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
              ),
            if (meals.isEmpty)
              Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('Sin apuntar todavía', style: theme.textTheme.bodySmall))
            else
              for (final meal in meals)
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(meal.food.name),
                          Text(meal.source == null ? '${meal.grams} g' : '${meal.grams} g · ${meal.source}', style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ),
                    Text('${meal.calories} kcal', style: theme.textTheme.bodySmall),
                    IconButton(onPressed: () => onDelete(meal), icon: const Icon(Icons.delete_outline), tooltip: 'Borrar'),
                  ],
                ),
          ],
        ),
      ),
    );
  }
}
