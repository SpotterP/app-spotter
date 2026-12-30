import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'tick_ring_gauge.dart';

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

// Cuánto del anillo se rellena: lo comido sobre el objetivo, entre 0 y 1. Sin objetivo, vacío
double ringFraction(int eaten, int? goal) {
  if (goal == null || goal <= 0) return 0;
  return (eaten / goal).clamp(0.0, 1.0);
}

// El anillo de kcal de Comidas: lo comido en el centro, "de N kcal" y debajo cuánto queda.
// Sin objetivo, el anillo va vacío y debajo sale un aviso para ponerlo en el perfil.
class MealsRing extends StatelessWidget {
  final int eaten;
  final int? goal;

  const MealsRing({super.key, required this.eaten, required this.goal});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final track = dark ? AppColors.darkBorder : AppColors.lightBorder;
    final over = goal != null && eaten > goal!;
    final color = over ? (dark ? AppColors.darkDanger : AppColors.lightDanger) : AppColors.spot;
    final goal_ = goal;

    return Column(
      children: [
        TickRingGauge(
          value: ringFraction(eaten, goal),
          size: 180,
          strokeWidth: 12,
          tickCount: 48,
          tickLength: 6,
          trackColor: track,
          progressColor: color,
          valueText: formatKcal(eaten),
          subtitle: goal_ == null ? 'kcal' : 'de ${formatKcal(goal_)} kcal',
          semanticsLabel: goal_ == null ? '${formatKcal(eaten)} kcal' : '${formatKcal(eaten)} de ${formatKcal(goal_)} kcal',
        ),
        const SizedBox(height: 12),
        if (goal_ == null)
          const Text('Pon tu objetivo de calorías en tu perfil para ver cuánto te queda', textAlign: TextAlign.center)
        else
          Text(
            eaten > goal_ ? 'Te has pasado ${formatKcal(eaten - goal_)} kcal' : 'Te quedan ${formatKcal(goal_ - eaten)} kcal',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
      ],
    );
  }
}
