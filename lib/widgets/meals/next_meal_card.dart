import 'package:flutter/material.dart';

import '../kit/kit.dart';
import 'calorie_balance.dart';

// La franja que toca apuntar según la hora, o null si a esa hora no toca ninguna
String? mealDueAt(DateTime time) {
  if (time.hour >= 18) return 'cena';
  if (time.hour >= 12 && time.hour < 17) return 'comida';
  if (time.hour >= 5 && time.hour < 12) return 'desayuno';
  return null;
}

// La tarjeta dorada de Comidas: la comida que falta por apuntar ahora
class NextMealCard extends StatelessWidget {
  final DateTime now;
  final String time;
  // Las kcal que quedan para el objetivo, o null si no hay objetivo
  final int? left;
  final VoidCallback onAdd;
  final VoidCallback? onRepeat;

  const NextMealCard({super.key, required this.now, required this.time, required this.left, required this.onAdd, this.onRepeat});

  @override
  Widget build(BuildContext context) {
    final ink = onMetal(context, Metal.gold);
    final text = Theme.of(context).textTheme.bodyLarge?.copyWith(color: ink);
    final (title, button, repeat) = switch (time) {
      'desayuno' => ('Falta el desayuno', 'Apuntar el desayuno', 'Desayunar lo mismo que ayer'),
      'comida' => ('Falta la comida', 'Apuntar la comida', 'Comer lo mismo que ayer'),
      _ => ('Falta la cena', 'Apuntar la cena', 'Cenar lo mismo que ayer'),
    };
    final calories = left;
    final detail = calories == null
        ? 'Apúntala para llevar la cuenta del día.'
        : calories > 0
            ? 'Te caben ${formatKcal(calories)} kcal.'
            : 'Ya has llegado a tus calorías. Algo ligero va bien.';
    final clock = '${now.hour}:${now.minute.toString().padLeft(2, '0')}';

    return MetalSurface(
      metal: Metal.gold,
      radius: 32,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(now.hour == 1 ? 'Es la $clock' : 'Son las $clock', style: text?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(title.toUpperCase(), semanticsLabel: title, style: displayStyle(context, size: 31, color: ink)),
          const SizedBox(height: 6),
          Text(detail, style: text),
          const SizedBox(height: 16),
          MetalButton(label: button, kind: MetalButtonKind.dark, onPressed: onAdd),
          if (onRepeat != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: TextButton.icon(
                style: TextButton.styleFrom(minimumSize: const Size(44, 44), foregroundColor: ink),
                onPressed: onRepeat,
                icon: const Icon(Icons.autorenew, size: 20),
                label: Text(repeat),
              ),
            ),
        ],
      ),
    );
  }
}
