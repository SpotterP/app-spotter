import 'package:flutter/material.dart';

import '../../models/meal.dart';
import '../../theme/app_palette.dart';
import '../kit/kit.dart';

// Un alimento del catálogo que se puede elegir
class FoodRow extends StatelessWidget {
  final Food food;
  final VoidCallback onTap;
  final bool last;

  const FoodRow({super.key, required this.food, required this.onTap, this.last = false});

  @override
  Widget build(BuildContext context) {
    // La fila es el botón para añadir el alimento: el lector de pantalla y el tooltip dicen
    // cuál, no solo «botón» (#355)
    final label = 'Añadir ${food.name}';
    return Tooltip(
      message: label,
      // El nombre ya va en Semantics: sin esto el lector lo diría dos veces
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: KitRow(
          title: food.name,
          subtitle: '${food.caloriesPer100g} kcal por 100 g',
          trailing: Icon(Icons.add, color: context.palette.ink),
          onTap: onTap,
          last: last,
        ),
      ),
    );
  }
}
