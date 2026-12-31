import 'package:flutter/material.dart';

import '../theme/app_palette.dart';
import '../utils/meal_math.dart';
import 'kit/kit.dart';
import 'meals/meal_bar.dart';
import 'odometer_text.dart';

// Proteína, hidratos y grasa del día en tres columnas.
// Cada barra es la parte que supone de los gramos del día: el producto no tiene objetivos de macros.
class MacrosCard extends StatelessWidget {
  final MacroTotals macros;

  const MacrosCard({super.key, required this.macros});

  @override
  Widget build(BuildContext context) {
    final columns = [
      ('Proteína', 'Proteína', macros.protein),
      ('Hidratos', 'Hidratos', macros.carbs),
      ('Grasa', 'Grasas', macros.fat),
    ];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < columns.length; i++) ...[
          if (i > 0) const SizedBox(width: 14),
          Expanded(child: _column(context, columns[i].$1, columns[i].$2, columns[i].$3)),
        ],
      ],
    );
  }

  Widget _column(BuildContext context, String label, String spoken, double grams) {
    final muted = Theme.of(context).textTheme.bodyMedium?.copyWith(color: context.palette.inkMuted);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: muted),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              OdometerText(value: formatGrams(grams), style: displayStyle(context, size: 20, height: 1.2)),
              Text(' g', style: muted),
            ],
          ),
        ),
        const SizedBox(height: 7),
        MealBar(value: macroShare(grams, macros), height: 7, semanticsLabel: '$spoken ${formatGrams(grams)} gramos'),
      ],
    );
  }
}
