import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../kit/kit.dart';
import 'meal_bar.dart';

// 1450 -> "1.450" (separador de miles a la española)
String formatKcal(int value) {
  final digits = value.abs().toString();
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write('.');
    out.write(digits[i]);
  }
  return value < 0 ? '-$out' : out.toString();
}

// Cuánto de la barra se rellena: lo comido sobre el objetivo, entre 0 y 1. Sin objetivo, vacía
double budgetFraction(int eaten, int? goal) {
  if (goal == null || goal <= 0) return 0;
  return (eaten / goal).clamp(0.0, 1.0);
}

// Lo que queda hoy, en grande, con su barra. En otros días enseña lo comido.
// Sin objetivo enseña lo comido y avisa de que se pone en el perfil.
class CalorieBalance extends StatelessWidget {
  final int eaten;
  final int? goal;
  final bool isToday;

  const CalorieBalance({super.key, required this.eaten, required this.goal, this.isToday = true});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final muted = Theme.of(context).textTheme.bodyLarge?.copyWith(color: palette.inkMuted);
    final target = goal;
    final over = isToday && target != null && eaten > target;

    final String lead;
    final int figure;
    final String detail;
    if (target == null) {
      lead = isToday ? 'Llevas' : 'Comiste';
      figure = eaten;
      detail = 'kcal';
    } else if (!isToday) {
      lead = 'Comiste';
      figure = eaten;
      detail = 'de ${formatKcal(target)} kcal';
    } else if (over) {
      lead = 'Te has pasado';
      figure = eaten - target;
      detail = 'kcal de tu objetivo de ${formatKcal(target)}';
    } else {
      lead = 'Te quedan';
      figure = target - eaten;
      detail = 'kcal de las ${formatKcal(target)} de hoy';
    }

    return Column(
      children: [
        Text(lead, style: Theme.of(context).textTheme.bodyLarge),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(formatKcal(figure), style: displayStyle(context, size: 84, color: over ? palette.danger : palette.ink)),
        ),
        Text(detail, textAlign: TextAlign.center, style: muted),
        if (target == null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('Pon tu objetivo de calorías en tu perfil para ver cuánto te queda', textAlign: TextAlign.center, style: muted),
          ),
        const SizedBox(height: 14),
        MealBar(
          value: budgetFraction(eaten, goal),
          semanticsLabel: target == null ? '${formatKcal(eaten)} kcal' : '${formatKcal(eaten)} de ${formatKcal(target)} kcal',
        ),
      ],
    );
  }
}
