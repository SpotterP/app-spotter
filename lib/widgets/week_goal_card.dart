import 'package:flutter/material.dart';

// "Esta semana: 2 de 4": los entrenos de la semana frente al objetivo, con una barra de segmentos
// (un trozo por entreno del objetivo, amarillo los hechos) y el enlace "Cambiar" al objetivo semanal.
class WeekGoalCard extends StatelessWidget {
  final int done;
  final int goal;
  final VoidCallback onChange;

  const WeekGoalCard({super.key, required this.done, required this.goal, required this.onChange});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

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
          ],
        ),
      ),
    );
  }
}
