import 'package:flutter/material.dart';

import '../utils/streak_pet.dart';

// "Esta semana: 2 de 4": los entrenos de la semana frente al objetivo, con la mascota y la racha,
// una barra de segmentos (un trozo por entreno del objetivo, amarillo los hechos) y el enlace "Cambiar".
class WeekGoalCard extends StatelessWidget {
  final int done;
  final int goal;
  final VoidCallback onChange;
  // Semanas de racha, para la mascota y la frase de debajo (0 = sin racha)
  final int weeklyStreak;

  const WeekGoalCard({super.key, required this.done, required this.goal, required this.onChange, this.weeklyStreak = 0});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final stage = petStage(weeklyStreak);

    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: scheme.outlineVariant)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: scheme.surfaceContainerHighest, shape: BoxShape.circle),
                  child: Center(child: Text(petIcons[stage]!, style: const TextStyle(fontSize: 24))),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text('Esta semana: $done de $goal', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold))),
                TextButton(onPressed: onChange, child: const Text('Cambiar')),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (var i = 0; i < goal; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: Container(
                      key: Key('goal-segment-$i'),
                      height: 8,
                      decoration: BoxDecoration(color: i < done ? scheme.primary : scheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(4)),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Text(
              weeklyStreak == 0
                  ? 'Cumple tu objetivo esta semana para que nazca tu mascota'
                  : 'Racha de $weeklyStreak semanas · tu mascota es una ${petNames[stage]}',
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}