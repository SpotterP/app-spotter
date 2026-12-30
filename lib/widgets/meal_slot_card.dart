import 'package:flutter/material.dart';

import '../models/meal.dart';
import '../utils/meal_math.dart';
import 'tactile_press.dart';

// Las cuatro franjas que enseña Comidas, en el orden del día. La API guarda la merienda como snack
const slotOrder = ['desayuno', 'comida', 'snack', 'cena'];

// El nombre de la franja tal y como lo ve el usuario
String slotLabel(String time) => time == 'snack' ? 'Merienda' : mealTimeLabel(time);

// Los macros de una comida en una línea ("P 46,5 · H 0 · G 5,4"), o null si no trae ninguno.
// Así una comida apuntada antes de que existieran los macros sale igual que siempre.
String? mealMacrosLabel(Meal meal) {
  final parts = <String>[
    if (meal.protein != null) 'P ${formatGrams(meal.protein!)}',
    if (meal.carbs != null) 'H ${formatGrams(meal.carbs!)}',
    if (meal.fat != null) 'G ${formatGrams(meal.fat!)}',
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}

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
    // Con las animaciones reducidas todo va directo: el subtotal se cruza al instante y el
    // AnimatedSize se salta (el contenido cambia de tamaño sin animarse)
    final reduced = MediaQuery.disableAnimationsOf(context);
    final motion = reduced ? Duration.zero : const Duration(milliseconds: 260);
    final subtotal = meals.isEmpty ? '—' : '$calories kcal';

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(label, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold))),
                // El subtotal se cruza con fundido cuando cambia la suma; con animaciones
                // reducidas el cruce es instantáneo
                AnimatedSwitcher(
                  duration: motion,
                  child: Text(subtotal, key: ValueKey<String>(subtotal), style: theme.textTheme.titleSmall),
                ),
                // El feedback táctil va dentro del botón: TactilePress sin callbacks no le
                // roba el tap al IconButton
                TactilePress(
                  child: IconButton(onPressed: onAdd, icon: const Icon(Icons.add), tooltip: 'Apuntar en $label'),
                ),
              ],
            ),
            // Al añadir o borrar comidas la franja crece y encoge suave en vez de saltar
            if (reduced)
              _slotBody(theme, meals)
            else
              AnimatedSize(
                duration: motion,
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: _slotBody(theme, meals),
              ),
          ],
        ),
      ),
    );
  }

  // El cuerpo de la franja: el resumen de nombres, el aviso de vacía o las filas de comidas
  Widget _slotBody(ThemeData theme, List<Meal> meals) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
                      // Los macros de la comida, solo los que trae: las comidas de antes no inventan valores
                      if (mealMacrosLabel(meal) != null) Text(mealMacrosLabel(meal)!, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                Text('${meal.calories} kcal', style: theme.textTheme.bodySmall),
                // El feedback táctil del borrado va dentro del botón, sin robarle el tap
                TactilePress(
                  child: IconButton(onPressed: () => onDelete(meal), icon: const Icon(Icons.delete_outline), tooltip: 'Borrar'),
                ),
              ],
            ),
      ],
    );
  }
}