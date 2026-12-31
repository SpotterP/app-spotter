import 'package:flutter/material.dart';

import '../../models/meal.dart';
import '../../theme/app_palette.dart';
import '../../utils/meal_math.dart';
import '../kit/kit.dart';
import 'calorie_balance.dart';

// Lo que se suele comer: un toque lo apunta otra vez con la misma cantidad
class HabitualList extends StatelessWidget {
  final List<Meal> meals;
  final ValueChanged<Meal>? onAdd;

  const HabitualList({super.key, required this.meals, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < meals.length; i++)
          Semantics(
            button: true,
            hint: 'Añadir',
            child: KitRow(
              title: meals[i].food.name,
              subtitle: _detail(meals[i]),
              trailing: Icon(Icons.add, color: context.palette.ink),
              onTap: onAdd == null ? null : () => onAdd!(meals[i]),
              last: i == meals.length - 1,
            ),
          ),
      ],
    );
  }

  String _detail(Meal meal) {
    final calories = '${formatKcal(meal.calories)} kcal';
    final protein = meal.protein;
    return protein == null ? calories : '$calories, ${formatGrams(protein)} g de proteína';
  }
}
