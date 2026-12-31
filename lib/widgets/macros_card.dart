import 'package:flutter/material.dart';

import '../theme/app_palette.dart';
import '../utils/meal_math.dart';
import 'health_buffer_bar.dart';
import 'odometer_text.dart';
import 'chrome_card.dart';

// Proteína, hidratos y grasas del día, junto al anillo de calorías de Comidas.
// Cada macro enseña sus gramos y una barra con la parte que supone de los gramos del día:
// no se inventan objetivos de nutrición que el producto no tiene.
class MacrosCard extends StatelessWidget {
  final MacroTotals macros;

  const MacrosCard({super.key, required this.macros});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final dark = theme.brightness == Brightness.dark;
    // Tres tonos del acento del tema, del más fuerte al más suave, como en la web
    final colors = dark
        ? [palette.accent, palette.figureIntensity[2], palette.figureIntensity[1]]
        : [palette.accent, palette.figureIntensity[2], palette.figureIntensity[3]];
    final rows = [
      ('Proteína', macros.protein, colors[0]),
      ('Hidratos', macros.carbs, colors[1]),
      ('Grasas', macros.fat, colors[2]),
    ];

    return ChromeCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Proteína, hidratos y grasas', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            for (final row in rows) _MacroRow(label: row.$1, grams: row.$2, color: row.$3, share: macroShare(row.$2, macros)),
          ],
        ),
      ),
    );
  }
}

class _MacroRow extends StatelessWidget {
  final String label;
  final double grams;
  final Color color;
  final double share;

  const _MacroRow({required this.label, required this.grams, required this.color, required this.share});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(width: 88, child: Text(label, style: theme.textTheme.bodySmall)),
          SizedBox(
            width: 64,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              // Los gramos rodan como un odómetro: las cifras cambian suavemente
              child: OdometerText(value: '${formatGrams(grams)} g', style: theme.textTheme.bodySmall),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: HealthBufferBar(
              value: share,
              height: 10,
              fillColor: color,
              // La barra no añade información que no esté ya en los gramos: se lee fuera
              semanticsLabel: '$label ${formatGrams(grams)} gramos',
            ),
          ),
        ],
      ),
    );
  }
}
