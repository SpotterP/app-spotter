import 'package:flutter/material.dart';

import '../models/meal.dart';
import '../theme/app_palette.dart';
import 'kit/kit.dart';
import 'meals/calorie_balance.dart';
import 'meals/meal_detail_sheet.dart';
import 'meals/meal_row.dart';
import 'tactile_press.dart';

// Las cuatro franjas que enseña Comidas, en el orden del día
const slotOrder = ['desayuno', 'comida', 'snack', 'cena'];

// El nombre de la franja tal y como lo ve el usuario
String slotLabel(String time) => mealTimeLabel(time);

// Una franja de Comidas: su nombre, las kcal que suma, un + para apuntar en ella y sus alimentos.
// Se toca un alimento para ver sus datos y se desliza a la izquierda para quitarlo.
class MealSlotCard extends StatelessWidget {
  final String time;
  final List<Meal> meals;
  final VoidCallback onAdd;
  final void Function(Meal meal) onDelete;
  // Lo que se comió en esta franja el día anterior, para repetirlo si hoy está vacía
  final List<Meal> previous;
  final VoidCallback? onRepeat;

  const MealSlotCard({super.key, required this.time, required this.meals, required this.onAdd, required this.onDelete, this.previous = const [], this.onRepeat});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final label = slotLabel(time);
    final calories = meals.fold<int>(0, (sum, meal) => sum + meal.calories);
    // Con las animaciones reducidas todo va directo
    final reduced = reducedMotion(context);
    final motion = reduced ? Duration.zero : const Duration(milliseconds: 260);
    final subtotal = meals.isEmpty ? '' : '${formatKcal(calories)} kcal';

    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Row(
              children: [
                Expanded(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 7,
                    children: [
                      Semantics(header: true, child: Text(label, style: theme.textTheme.bodyLarge?.copyWith(fontSize: 19, fontWeight: FontWeight.w700))),
                      AnimatedSwitcher(
                        duration: motion,
                        child: Text(subtotal, key: ValueKey<String>(subtotal), style: theme.textTheme.bodyLarge?.copyWith(color: palette.inkMuted)),
                      ),
                    ],
                  ),
                ),
                TactilePress(
                  child: RoundMetalButton(icon: Icons.add, tooltip: 'Apuntar en $label', onPressed: onAdd, size: 44),
                ),
              ],
            ),
          ),
          if (reduced)
            _body(context)
          else
            AnimatedSize(duration: motion, curve: Curves.easeOutCubic, alignment: Alignment.topCenter, child: _body(context)),
        ],
      ),
    );
  }

  Widget _body(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyLarge?.copyWith(color: context.palette.inkMuted);

    if (meals.isEmpty) {
      if (previous.isNotEmpty && onRepeat != null) {
        return Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            style: TextButton.styleFrom(minimumSize: const Size(44, 44), foregroundColor: context.palette.accentText),
            onPressed: onRepeat,
            icon: const Icon(Icons.autorenew, size: 18),
            label: Text('Repetir: ${previous.map((meal) => meal.food.name).join(', ')}', maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
        );
      }
      return Padding(padding: const EdgeInsets.fromLTRB(4, 2, 4, 0), child: Text('Sin apuntar', style: muted));
    }

    return Column(
      children: [
        for (var i = 0; i < meals.length; i++)
          SwipeToDelete(
            key: ValueKey('meal-${meals[i].id}'),
            onDelete: () => onDelete(meals[i]),
            child: MealRow(
              name: meals[i].food.name,
              calories: '${formatKcal(meals[i].calories)} kcal',
              onTap: () => showMealDetail(context, meals[i], onDelete),
              last: i == meals.length - 1,
            ),
          ),
      ],
    );
  }
}
